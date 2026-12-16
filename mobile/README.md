# AgriFarm Mobile (Flutter)

Ứng dụng di động offline-first: Flutter + Riverpod + Drift, tổ chức theo tính năng
(`lib/features/<tính năng>/{data,domain,presentation}`), theo ADR-001, ADR-004 đến ADR-006.

## Chạy

```bash
flutter pub get
# Android emulator gọi API trên máy chủ cục bộ qua 10.0.2.2
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8081/api/v1
```

## Sinh code Drift

Sau khi sửa bảng trong `lib/core/database/app_database.dart`:

```bash
dart run build_runner build --delete-conflicting-outputs
```

File `app_database.g.dart` được commit; CI kiểm tra file này khớp với code.

## Kiểm thử

```bash
flutter analyze
flutter test
```
