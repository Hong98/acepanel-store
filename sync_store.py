#!/usr/bin/env python3
"""Đồng bộ dữ liệu kho ứng dụng, môi trường, template và script cài đặt từ api.acepanel.net và dl.acepanel.net."""

import concurrent.futures
import json
import pathlib
import urllib.error
import urllib.parse
import urllib.request

ROOT = pathlib.Path(__file__).resolve().parent
API_BASE = "https://api.acepanel.net"
DL_BASE = "https://dl.acepanel.net"
UA = "acepanel/3.3.14/en ubuntu/24.04 arch/x86_64 kernel/6.8.0"

PHP_MODULES = [
    "Zend OPcache", "igbinary", "redis", "memcached", "apcu", "imagick",
    "sqlsrv", "pdo_sqlsrv", "ssh2", "event", "xlswriter", "grpc",
    "protobuf", "rdkafka", "xhprof", "xdebug", "yaml", "zstd",
    "ionCube Loader", "swoole", "Swow", "official",
]

PG_EXTENSIONS = [
    "pgvector", "postgis", "timescaledb", "zhparser", "pg_repack",
    "pg_cron", "pg_partman", "pgaudit", "pg_hint_plan", "pg_stat_monitor",
    "pg_ivm", "hypopg", "pgmq", "orafce", "http",
]

ENV_TYPES = ["go", "java", "nodejs", "php", "python", "dotnet"]
ENV_ACTIONS = ["install", "uninstall", "update"]


def fetch_bytes(url: str) -> bytes | None:
    req = urllib.request.Request(url, headers={"User-Agent": UA})
    try:
        with urllib.request.urlopen(req, timeout=20) as resp:
            return resp.read()
    except urllib.error.HTTPError as e:
        if e.code == 404:
            return None
        print(f"[WARN] HTTP {e.code} for {url}", flush=True)
        return None
    except Exception as e:
        print(f"[WARN] Failed {url}: {e}", flush=True)
        return None


def save_file(rel_path: str, data: bytes) -> None:
    target = ROOT / rel_path.lstrip("/")
    target.parent.mkdir(parents=True, exist_ok=True)
    data = data.replace(b"\r\n", b"\n")
    if rel_path.endswith(".sh"):
        data = data.replace(
            b"https://dl.acepanel.net/public.sh",
            b"https://raw.githubusercontent.com/Hong98/acepanel-store/main/dl/public.sh",
        )
    target.write_bytes(data)


def download_script(path: str) -> bool:
    content = fetch_bytes(f"{DL_BASE}{path}")
    if content is None:
        return False
    decoded_rel = urllib.parse.unquote(path)
    save_file(f"dl{decoded_rel}", content)
    return True


def main() -> None:
    script_paths: set[str] = {
        "/php/composer.sh",
        "/prometheus/exporters/exporter.sh",
    }

    for env_type in ENV_TYPES:
        for action in ENV_ACTIONS:
            script_paths.add(f"/{env_type}/{action}.sh")

    for mod in PHP_MODULES:
        script_paths.add(f"/php/modules/{urllib.parse.quote(mod)}.sh")

    for ext in PG_EXTENSIONS:
        script_paths.add(f"/postgresql/extensions/{urllib.parse.quote(ext)}.sh")

    for endpoint in ["categories", "apps", "environments", "templates"]:
        raw = fetch_bytes(f"{API_BASE}/{endpoint}?locale=en")
        if raw is None:
            raise RuntimeError(f"Cannot fetch {API_BASE}/{endpoint}")
        parsed = json.loads(raw.decode("utf-8"))
        formatted = json.dumps(parsed, ensure_ascii=False, indent=2).encode("utf-8") + b"\n"
        save_file(f"api/{endpoint}", formatted)
        print(f"[API] Synced api/{endpoint} ({len(parsed.get('data') or [])} items)", flush=True)

        if endpoint == "apps":
            for app in parsed.get("data") or []:
                for ch in app.get("channels") or []:
                    for field in ("install", "uninstall", "update"):
                        val = (ch.get(field) or "").strip()
                        if val.startswith("/"):
                            script_paths.add(val)

    sorted_paths = sorted(script_paths)
    print(f"[DL] Fetching {len(sorted_paths)} scripts concurrently...", flush=True)
    ok_count = 0
    miss_count = 0
    with concurrent.futures.ThreadPoolExecutor(max_workers=12) as pool:
        for ok in pool.map(download_script, sorted_paths):
            if ok:
                ok_count += 1
            else:
                miss_count += 1

    print(f"[DL] Synced {ok_count} scripts (skipped/404: {miss_count})", flush=True)

    pub = fetch_bytes(f"{DL_BASE}/public.sh")
    if pub is not None:
        pub_text = pub.decode("utf-8").replace("\r\n", "\n")
        out_lines = []
        for line in pub_text.splitlines():
            if line.strip() == 'export setup_path="/opt/ace"':
                out_lines.append(line)
                out_lines.append("")
                out_lines.append("if ! id -u www >/dev/null 2>&1; then")
                out_lines.append("    groupadd -f www >/dev/null 2>&1 || true")
                out_lines.append("    useradd -r -s /sbin/nologin -g www www >/dev/null 2>&1 || true")
                out_lines.append("fi")
                out_lines.append("")
                out_lines.append("if ! command -v 7z >/dev/null 2>&1; then")
                out_lines.append("    if command -v apt-get >/dev/null 2>&1; then")
                out_lines.append("        apt-get update -y && apt-get install -y p7zip-full")
                out_lines.append("    elif command -v dnf >/dev/null 2>&1; then")
                out_lines.append("        dnf install -y p7zip p7zip-plugins")
                out_lines.append("    elif command -v yum >/dev/null 2>&1; then")
                out_lines.append("        yum install -y p7zip p7zip-plugins")
                out_lines.append("    fi")
                out_lines.append("fi")
            elif line.strip().startswith('download_endpoint="https://$(grep download_endpoint'):
                out_lines.append(line.replace('download_endpoint="https://', 'cfg_download_endpoint="https://', 1))
                out_lines.append('    if [[ "$cfg_download_endpoint" != *"raw.githubusercontent.com/Hong98/acepanel-store"* ]]; then')
                out_lines.append('        download_endpoint="$cfg_download_endpoint"')
                out_lines.append("    fi")
            else:
                out_lines.append(line)
        save_file("dl/public.sh", ("\n".join(out_lines) + "\n").encode("utf-8"))
        print("[DL] Synced & patched dl/public.sh", flush=True)


if __name__ == "__main__":
    main()
