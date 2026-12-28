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
- Blue: Qwen3-1.7B qua WebLLM/WebGPU hoặc Qwen3-0.6B qua Transformers.js/WASM (CPU) chạy trên thiết bị trong bản Web độc lập và Flutter Web, chỉ sau khi người dùng chủ động tải. Một lần gửi tạo một câu chỉnh sửa, bản dịch và phiên âm nếu mô hình có thể cung cấp; không gửi lịch sử hội thoại. Nếu AI chưa sẵn sàng hoặc lỗi, dùng bộ quy tắc tiếng Việt và bộ dịch hiện có; với ngôn ngữ khác giữ nguyên câu. Kết quả AI có thể sai. Xem [quy chuẩn Blue](docs/BLUE_BEHAVIOR.md). Dịch lời nói đối phương và khi tắt Blue vẫn dùng adapter dịch riêng. Chưa có AI native, tự nhận diện ngôn ngữ, micro/dịch native hoặc Firestore; không đồng bộ giữa thiết bị.
- Bản xem thử Web độc lập trong `review/`, không phải bản build Flutter và không đăng nhập. Dữ liệu lưu trong localStorage của trình duyệt. Nếu khung xem trước không cho phép truy cập microphone, mở trực tiếp trang HTTPS trong trình duyệt và kiểm tra quyền; không vượt qua chính sách của thiết bị. Không phải mọi trình duyệt hoặc thiết bị đều hỗ trợ Translator. Chạy kiểm thử với `node review/check.cjs`, `dart tool/check_data.dart`, `dart tool/check_draft.dart`. Chạy Flutter đầy đủ theo phần "Chạy thử".

## Web độc lập và bộ dịch dự phòng

- Bản Web xem thử độc lập được đưa lên GitHub Pages tại https://lytandat632001.github.io/VietTranslate/review/ qua workflow Deploy Web. App Flutter vẫn nằm ở đường dẫn gốc. Dữ liệu đã lưu ở origin cũ không tự chuyển sang GitHub Pages.
- Microphone chỉ hoạt động khi trang, trình duyệt và hệ điều hành cho phép. Nếu khung xem trước chặn, mở bản Web độc lập trong trình duyệt trực tiếp; không bỏ qua quyền hoặc chính sách quản lý thiết bị.
- Nếu Chrome Translator không hỗ trợ, bản Web có lựa chọn tải M2M100 (Meta, MIT; bản ONNX Xenova, q8) qua Transformers.js 3.8.1 và OpenCC-js 1.0.5 cho hai kiểu chữ Trung Quốc. Một mô hình dùng cả sáu ngôn ngữ, các chiều dịch không cần API có phí. Tải model khoảng 650–700 MB lần đầu; người dùng phải xác nhận. Mô hình chạy bằng WebAssembly trong Web Worker, câu chat không gửi đến dịch vụ dịch từ xa. Dùng bộ nhớ đệm trình duyệt nếu được hỗ trợ.
- Tài liệu: https://huggingface.co/facebook/m2m100_418M ; https://huggingface.co/Xenova/m2m100_418M ; https://huggingface.co/docs/transformers.js/v3.8.1/en/installation ; https://github.com/nk2028/opencc-js.
- Chưa bảo đảm đủ RAM/dung lượng hoặc tải được mô hình trên mọi thiết bị. Gói fallback chỉ có trong bản Web độc lập hiện tại; Flutter vẫn sử dụng adapter Chrome, chưa có tích hợp native. Chạy `node review/check.cjs` để kiểm tra giao thức worker, hàng đợi, hủy và xử lý lỗi bằng mock. Bản Web tự chạy thử infer một câu mẫu khi model được tải thật.

## Blue AI trên Web (miễn phí theo lượt xử lý tại máy)

- Chế độ tự động: kiểm tra GPU trước khi tải trọng số. Nếu có WebGPU, dùng Qwen3-1.7B MLC q4f16_1 hoặc q4f32_1 qua WebLLM 0.2.79 (khoảng 1 GB). Nếu không có GPU, dùng Qwen3-0.6B ONNX q8 qua Transformers.js 3.8.1/WebAssembly CPU (trọng số 618 MB, cộng thư viện; khoảng 650 MB). Có thể chọn CPU trực tiếp khi GPU khởi động lỗi. Không có API Key hoặc trả phí theo yêu cầu; cần đủ RAM, lưu trữ và thời gian. CPU xử lý sửa câu, dịch đúng câu đã sửa, rồi phiên âm bằng những lượt suy luận ngắn riêng; có thể chậm hoặc ít chính xác hơn. Không bảo đảm tương thích mọi thiết bị.
- Trên Web độc lập, bấm **Tải Blue AI** ở Home, Cài đặt hoặc hội thoại. Trên Flutter Web, bấm **Tải Blue AI** trong Live Conversation. Chọn tự động hoặc CPU và xác nhận trước khi tải; có thể hủy. Nếu GPU lỗi sau khi đã tải, chọn CPU trong lần tải tiếp theo; không tự tải thêm một mô hình. Mỗi origin có cache riêng. Nếu mở lại trang/hội thoại, cần bật lại mô hình; trình duyệt có thể dùng cache hoặc tải lại nếu cache bị xóa. Không tự động tải mô hình hoặc gọi dịch vụ từ xa.
- Chỉ khi mô hình đã tải và đạt một lần tự kiểm thử infer thực tế, nút chuyển trạng thái sẵn sàng. Nếu Blue đang tải sau khi được xác nhận, tối đa 5 câu chờ trong hàng đợi thay vì bị chuyển ngay sang quy tắc. Người dùng nhập câu rồi nhấn gửi như trước; Blue xử lý từng câu riêng, tắt chế độ suy luận dài, hiện đúng một đề xuất, không tự phát TTS, không tự gửi vào ứng dụng khác. Chỉ 600 ký tự/lượt AI để giới hạn ngữ cảnh; câu dài hơn và lỗi xử lý dùng dự phòng có nhãn. Phiên âm từ AI là gợi ý, không bảo đảm hoàn toàn chính xác.
- WebLLM/WebGPU và Transformers.js/WASM chạy trong Web Worker, không truyền bản nháp đến máy chủ; chỉ tải thư viện và tài nguyên mô hình công khai từ CDN, Hugging Face, GitHub. Bản Web độc lập và Flutter Web dùng chung `web/blue-ai/`. Để chạy riêng static review từ thư mục nguồn, đặt các trang `review/` tại thư mục con `review/` và sao chép `web/blue-ai/` vào thư mục cha dưới tên `blue-ai/` như GitHub Pages. Native Android/iOS giữ fallback cho tới khi có runtime được kiểm thử.
- Tài liệu: https://huggingface.co/Qwen/Qwen3-1.7B ; https://huggingface.co/mlc-ai/Qwen3-1.7B-q4f16_1-MLC ; https://huggingface.co/mlc-ai/Qwen3-1.7B-q4f32_1-MLC ; https://github.com/mlc-ai/web-llm ; https://huggingface.co/onnx-community/Qwen3-0.6B-ONNX ; https://huggingface.co/docs/transformers.js/v3.8.1/en/api/pipelines.
- Kiểm thử mô phỏng runtime/GPU/CPU, mẫu prompt không suy luận, hàng đợi, hủy, lỗi, timeout, kiểm tra JSON và giữ nguyên câu gốc: `node review/check.cjs`. Kiểm thử dùng engine giả lập, không tải trọng số ~1 GB trong CI. Cần kiểm tra infer và tốc độ trên CPU/GPU thật sau khi người dùng xác nhận tải.

## Mốc tiếp theo

Đo thử VAD và nhận diện giọng nói đa ngôn ngữ trên thiết bị thật, thử dịch Việt–Trung offline. Lời nói hợp lệ luôn ở trái, câu nhập ở phải. Dịch ngay khi có kết quả, chốt nhóm sau 10 giây im lặng. Khi bật Blue chỉ xử lý câu vừa gửi, giữ nguyên câu gốc và hiển thị đề xuất riêng. Khi tắt Blue vẫn dịch nguyên ý. Không tự phát âm. Lưu lịch sử và đồng bộ cần sự đồng ý riêng.
