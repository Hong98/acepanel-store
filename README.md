# AcePanel Store

Kho lưu trữ tĩnh (ứng dụng, môi trường, template container và script cài đặt) dành cho bản tùy biến [Hong98/acepanel](https://github.com/Hong98/acepanel).

## Cấu trúc thư mục

- `api/` — Dữ liệu JSON tĩnh cho `/categories`, `/apps`, `/environments`, `/templates`.
- `dl/` — Các script cài đặt, gỡ bỏ và cập nhật ứng dụng, môi trường, PHP module, PostgreSQL extension.
- `sync_store.py` — Script đồng bộ lại dữ liệu từ nguồn gốc `api.acepanel.net` và `dl.acepanel.net`.

## Đồng bộ dữ liệu từ nguồn gốc

```bash
python sync_store.py
```

## Changelog

### v1.0.0 — 2026-12-13
- Khởi tạo kho lưu trữ tĩnh và đồng bộ toàn bộ danh mục, ứng dụng, môi trường, template container cùng script cài đặt.
