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
- Trang chủ và bốn tab. Từ điển cá nhân với danh sách theo cặp trong sáu ngôn ngữ, từ/ý nghĩa/phiên âm/ghi chú, thêm sửa xóa và tra cứu chính xác; lịch sử lưu theo phiên hội thoại, xem lại, tìm kiếm và xóa. SharedPreferences lưu dữ liệu văn bản theo UID trên thiết bị; tự động lưu lịch sử cần bật tùy chọn hoặc lưu thủ công.
- Web: adapter nhận diện giọng nói qua SpeechRecognition của trình duyệt, có đồng ý trước khi kích hoạt và trạng thái lỗi/quyền. Hiển thị kết quả tạm và kết quả cuối; phân nhóm khoảng lặng mặc định 10 giây, gần đúng theo sự kiện nhận diện. Cần chọn ngôn ngữ nguồn. Không lưu âm thanh. Kiểm tra quyền microphone và thiết bị trước khi khởi động nhận diện. Để nghe loa ngoài, âm thanh được thu qua microphone; không đọc âm thanh nội bộ của cuộc gọi. Từ điển khớp nguyên văn được ưu tiên. Tạm dừng nhận diện trước khi đọc TTS, khi chuyển trang hoặc mất trạng thái hoạt động.
- Blue: sửa câu tiếng Việt theo quy tắc, bổ sung phần thiếu khi đủ rõ, sửa lỗi thường gặp và giữ cách nói tự nhiên, không ép lịch sự. Chỉ dùng câu vừa gửi; một số mẫu Việt–Trung có bản dịch khớp sẵn. Không phải AI tổng quát. Xem [quy chuẩn Blue và system prompt](docs/BLUE_BEHAVIOR.md). Dịch văn bản trên Chrome qua Translator API khi người dùng bật tính năng, tải gói ngôn ngữ nếu cần. Hỗ trợ theo khả năng thiết bị; Trung giản thể dùng mã zh, phồn thể zh-Hant. Tự động dịch theo cả hai chiều khi sẵn sàng, kể cả khi tắt Blue; không dùng API đám mây thay thế. Chưa tích hợp AI tinh chỉnh tổng quát, tự nhận diện ngôn ngữ, micro/dịch native hoặc Firestore. Không có đồng bộ dữ liệu giữa thiết bị.
- Bản xem thử Web độc lập trong `review/`, không phải bản build Flutter và không đăng nhập. Dữ liệu lưu trong localStorage của trình duyệt. Nếu khung xem trước không cho phép truy cập microphone, mở trực tiếp trang HTTPS trong trình duyệt và kiểm tra quyền; không vượt qua chính sách của thiết bị. Không phải mọi trình duyệt hoặc thiết bị đều hỗ trợ Translator. Chạy kiểm thử với `node review/check.cjs`, `dart tool/check_data.dart`, `dart tool/check_draft.dart`. Chạy Flutter đầy đủ theo phần "Chạy thử".

## Web độc lập và bộ dịch dự phòng

- Bản Web xem thử độc lập được đưa lên GitHub Pages tại https://lytandat632001.github.io/VietTranslate/review/ qua workflow Deploy Web. App Flutter vẫn nằm ở đường dẫn gốc. Dữ liệu đã lưu ở origin cũ không tự chuyển sang GitHub Pages.
- Microphone chỉ hoạt động khi trang, trình duyệt và hệ điều hành cho phép. Nếu khung xem trước chặn, mở bản Web độc lập trong trình duyệt trực tiếp; không bỏ qua quyền hoặc chính sách quản lý thiết bị.
- Nếu Chrome Translator không hỗ trợ, bản Web có lựa chọn tải M2M100 (Meta, MIT; bản ONNX Xenova, q8) qua Transformers.js 3.8.1 và OpenCC-js 1.0.5 cho hai kiểu chữ Trung Quốc. Một mô hình dùng cả sáu ngôn ngữ, các chiều dịch không cần API có phí. Tải model khoảng 650–700 MB lần đầu; người dùng phải xác nhận. Mô hình chạy bằng WebAssembly trong Web Worker, câu chat không gửi đến dịch vụ dịch từ xa. Dùng bộ nhớ đệm trình duyệt nếu được hỗ trợ.
- Tài liệu: https://huggingface.co/facebook/m2m100_418M ; https://huggingface.co/Xenova/m2m100_418M ; https://huggingface.co/docs/transformers.js/v3.8.1/en/installation ; https://github.com/nk2028/opencc-js.
- Chưa bảo đảm đủ RAM/dung lượng hoặc tải được mô hình trên mọi thiết bị. Gói fallback chỉ có trong bản Web độc lập hiện tại; Flutter vẫn sử dụng adapter Chrome, chưa có tích hợp native. Chạy `node review/check.cjs` để kiểm tra giao thức worker, hàng đợi, hủy và xử lý lỗi bằng mock. Bản Web tự chạy thử infer một câu mẫu khi model được tải thật.

## Mốc tiếp theo

Đo thử VAD và nhận diện giọng nói đa ngôn ngữ trên thiết bị thật, thử dịch Việt–Trung offline. Lời nói hợp lệ luôn ở trái, câu nhập ở phải. Dịch ngay khi có kết quả, chốt nhóm sau 10 giây im lặng. Khi bật Blue chỉ xử lý câu vừa gửi, giữ nguyên câu gốc và hiển thị đề xuất riêng. Khi tắt Blue vẫn dịch nguyên ý. Không tự phát âm. Lưu lịch sử và đồng bộ cần sự đồng ý riêng.
