# Viet Translate

Bản khởi tạo Flutter 0.1.0 dành cho giao tiếp trong công việc. Dự án có cấu trúc Android, iOS và Web. Windows để sau.

## Chạy thử

Dùng Flutter stable 3.50.4, Dart 3.14.4. Tại thư mục dự án, chạy

```sh
flutter pub get
flutter gen-l10n
flutter analyze
flutter test
flutter run -d chrome
```

Nếu chưa cấu hình Firebase, màn hình đăng nhập bị khóa và cho phép chọn ngôn ngữ. Không có tài khoản khách. Widget test dựng trực tiếp màn hình đã đăng nhập để kiểm tra bố cục mà không cần tài khoản thật.

## Cấu hình Google

Đăng ký ứng dụng theo nền tảng trong cùng dự án Firebase Spark. Bật duy nhất Google trong Authentication. Xác nhận mã định danh Android và iOS của dự án trước khi đăng ký. Bổ sung SHA-1 cho Android, URL scheme từ REVERSED_CLIENT_ID cho iOS, miền được phép cho Web. Xem [hướng dẫn Firebase](https://firebase.google.com/docs/auth/flutter/federated-auth).

Tạo tệp firebase.local.json riêng cho từng nền tảng, với giá trị client của app đã đăng ký tương ứng, theo cấu trúc

```json
{
  "FIREBASE_API_KEY": "",
  "FIREBASE_APP_ID": "",
  "FIREBASE_PROJECT_ID": "",
  "FIREBASE_SENDER_ID": "",
  "FIREBASE_AUTH_DOMAIN": "",
  "GOOGLE_WEB_CLIENT_ID": "",
  "GOOGLE_IOS_CLIENT_ID": ""
}
```

Chạy `flutter run -d chrome --dart-define-from-file=firebase.local.json` hoặc thay chrome bằng thiết bị phù hợp. Không thêm private key, client secret, service account hay token cá nhân vào app. Cấu hình client sẽ hiển thị trong bản build.

## Phạm vi

- Login Google qua Firebase, theo dõi phiên và đăng xuất. Chưa xác thực với dự án Firebase thực tế.
- Giao diện sáu ngôn ngữ, ghi nhớ locale và chế độ màu. zh là dự phòng của Flutter, không có lựa chọn thứ bảy.
- Trang chủ, chọn ngôn ngữ phiên, bốn tab, tra sáu thuật ngữ IT và đánh dấu trong phiên và nhập câu gốc trong RAM. Nếu bật lịch sử, câu đã gửi được giữ trong RAM đến khi tắt tùy chọn hoặc kết thúc phiên.
- Segmenter và Transcript thuần Dart có kiểm thử. Các mốc phụ 60 giây và 500 ký tự là tham số thử nghiệm tại ranh giới phát ngôn.
- Chưa nối luồng audio, dịch, Blue, tải mô hình, Drift và đồng bộ Firestore. Hội thoại mẫu Trung–Việt có nội dung cố định. Công tắc Blue hiện hoặc ẩn đề xuất mẫu. Loa chỉ đọc câu mẫu trên Web bằng giọng trình duyệt khi nhấn. Khoảng lặng trong cài đặt chỉ là lựa chọn thử nghiệm. Dịch văn bản mới hỗ trợ nhập. Có bốn mẫu câu ngoại tuyến trên màn hình đăng nhập và trong hội thoại. Không ghi âm và không gửi câu nhập ra bên ngoài.

## Mốc tiếp theo

Đo thử VAD và nhận diện giọng nói đa ngôn ngữ trên thiết bị thật, thử dịch Việt–Trung offline. Lời nói hợp lệ luôn ở trái, câu nhập ở phải. Dịch ngay khi có kết quả, chốt nhóm sau 10 giây im lặng. Khi bật Blue chỉ xử lý câu vừa gửi, giữ nguyên câu gốc và hiển thị đề xuất riêng. Khi tắt Blue vẫn dịch nguyên ý. Không tự phát âm. Lưu lịch sử và đồng bộ cần sự đồng ý riêng.
