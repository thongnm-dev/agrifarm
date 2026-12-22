# AgriFarm Mobile (Flutter)

Ứng dụng di động offline-first: Flutter + Riverpod + Drift, tổ chức theo tính năng
(`lib/features/<tính năng>/{data,domain,presentation}`), theo ADR-001, ADR-004 đến ADR-006.

## Chạy

```bash
flutter pub get
# Android emulator gọi API trên máy chủ cục bộ qua 10.0.2.2
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8081/api/v1
```

## Dùng không cần đăng nhập

Màn đăng nhập có nút "Dùng không cần đăng nhập". Khi đó `ApiClient` không gọi server: `GuestApi`
(`lib/features/guest/data/`) trả lời từ dữ liệu trên máy, `LocalBooks` tính thu chi, giá vốn, tồn kho theo
cùng quy tắc với backend (`internal/inventory/costing.go`, `internal/activity`, `internal/finance`).
Đổi quy tắc hoặc danh mục mặc định ở backend thì sửa cả hai nơi; `test/features/guest_test.dart` so danh mục hai bên.

Bản ghi vẫn vào `sync_outbox`. Khi đăng ký hoặc đăng nhập, `LocalFarmStore.ensureUploaded` tạo trang trại trên
server, đổi mã danh mục trên máy sang mã của server, rồi outbox được đẩy như bình thường.
Thời tiết, tưới, công nợ, thành viên, trợ lý, xuất file cần tài khoản.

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
