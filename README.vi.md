# 📸 Meme — AI-Powered Social Expense Management for Gen Z

<p align="center">
  <img src="assets/icons/meme_wordmark.png" alt="Meme Logo" width="220" onerror="this.style.display='none'"/>
</p>

<p align="center">
  <b>"Every expense tells a story."</b><br/>
  Ứng dụng quản lý chi tiêu cá nhân và quỹ nhóm cho Gen Z, tích hợp AI và chia sẻ khoảnh khắc cùng bạn bè.
</p>

<p align="center">
  <img src="https://img.shields.io/badge/Version-2.0.0-blue.svg?style=for-the-badge&logo=semver&logoColor=white" alt="Version 2.0.0"/>
  <img src="https://img.shields.io/badge/Flutter-02569B?style=for-the-badge&logo=flutter&logoColor=white" alt="Flutter"/>
  <img src="https://img.shields.io/badge/Dart-0175C2?style=for-the-badge&logo=dart&logoColor=white" alt="Dart"/>
  <img src="https://img.shields.io/badge/Firebase-FFCA28?style=for-the-badge&logo=firebase&logoColor=black" alt="Firebase"/>
  <img src="https://img.shields.io/badge/Cloud_Firestore-FFA000?style=for-the-badge&logo=firebase&logoColor=white" alt="Firestore"/>
  <img src="https://img.shields.io/badge/Platforms-Android%20%7C%20iOS-brightgreen?style=for-the-badge" alt="Platforms"/>
</p>

<p align="center"><a href="./README.md">English</a> · <strong>Tiếng Việt</strong></p>

---

## 🌟 Tổng quan dự án

**Meme** giúp Gen Z quản lý chi tiêu cá nhân và quỹ nhóm, với AI hỗ trợ quét hóa đơn, gợi ý danh mục và tạo caption. Bạn có thể lưu từng khoản thu chi kèm ảnh, video ngắn, caption hoặc địa điểm, rồi giữ riêng tư hoặc chia sẻ với bạn bè và thành viên trong nhóm.

### 🤝 Đội ngũ phát triển

**Đinh Duy Vinh** là người tạo ra Meme và phụ trách phát triển chính. [GitHub](https://github.com/duyvinh09/)

- **Trần Nguyễn Quốc Huy** phát triển AI quét hóa đơn để tự động điền tổng tiền và chọn danh mục. [GitHub](https://github.com/QHuy1202)
- **Lê Anh Nam** phát triển AI tạo caption. [GitHub](https://github.com/NamLe1808)
- **Phạm Ngọc Vũ** phát triển AI tự động chọn danh mục từ ảnh. [GitHub](https://github.com/Ngocvu2604)

---

## 🚀 Tính năng đã triển khai

> 📖 Xem tài liệu tính năng chi tiết trong [APP_FEATURES.md](./APP_FEATURES.md).

### 📸 1. Chụp ảnh và quay video

- **Camera khung vuông.** Chụp bằng camera trước hoặc sau. Ảnh và video từ camera trước giữ cách hiển thị như trong khung ngắm.
- **Video ngắn.** Quay video tối đa 5 giây, có tùy chọn âm thanh và tự tạo ảnh đại diện cho video.
- **Photobooth.** Chọn mẫu từ một đến bốn ô, chụp từng ảnh và xem ảnh ghép hoàn chỉnh trước khi đăng.
- **Quét hóa đơn.** Đọc phần hóa đơn trong khung chụp vuông ngay trên thiết bị. Hỗ trợ hóa đơn tiếng Việt và tiếng Anh, có thể điền tổng tiền và gợi ý danh mục để bạn kiểm tra.
- **Gợi ý danh mục từ ảnh.** Màn hình xem trước gợi ý danh mục dựa trên nội dung ảnh. Với Photobooth, app phân tích riêng ảnh đã chụp trong từng ô.
- **Caption phong cách Gen Z.** Tạo caption ngắn, vui, theo ngôn ngữ của nội dung bạn đã nhập. Khi ô caption trống, app dùng ngôn ngữ giao diện.
- **Nhập bằng giọng nói.** Tách số tiền, danh mục và loại giao dịch từ câu tiếng Việt hoặc tiếng Anh, chẳng hạn *“ăn bún bò 35k”* hay *“spent 50 on gas”*.
- **Đính kèm vị trí GPS.** Gắn tọa độ vào giao dịch và tra cứu tên địa điểm.

### 👥 2. Bảng tin, nhắn tin và quỹ nhóm

- **Quyền riêng tư.** Bài mới mặc định là Riêng tư. Bạn có thể chọn chia sẻ với bạn bè, bạn thân hoặc nhóm khi đăng.
- **Quỹ nhóm.** Theo dõi số dư chung, ghi nhận đóng góp và chi tiêu, xem lịch sử đóng góp của từng thành viên.
- **Bảng tin khoảnh khắc.** Xem bài của bạn bè, thả cảm xúc, trả lời và gắn thẻ. Bài đang tải xuất hiện ngay trong bảng tin kèm ảnh xem trước và trạng thái đang gửi.
- **Nhắn tin trực tiếp và theo nhóm.** Trò chuyện, xem ảnh và video, tùy chỉnh giao diện bong bóng chat.
- **Gợi ý địa điểm gần đây.** Ưu tiên địa điểm phù hợp với số dư quỹ và dùng mức giá ước tính trong dữ liệu khi có. Bạn có thể mở đường đi hoặc gọi nếu địa điểm có thông tin liên hệ.

### 📅 3. Lịch kỷ niệm dạng sợi chỉ

- **Lịch ảnh theo tháng.** Các ô ảnh theo ngày được nối bằng sợi chỉ nét đứt.
- **Phân biệt thu và chi bằng màu.** Viền xanh lá đánh dấu khoản thu, viền đỏ đánh dấu khoản chi.
- **Mốc kỷ niệm.** Lịch hiển thị ngày tạo tài khoản hoặc ngày bạn gửi Meme đầu tiên.
- **Chi tiết ngày và dòng thời gian.** Xem các giao dịch theo ngày. Ảnh của giao dịch chi tiêu nhóm có thẻ nhóm nhỏ để dễ nhận biết.

### 📊 4. Thống kê và bản đồ chi tiêu

- **Biểu đồ tương tác.** Xem thu chi theo ngày, tuần, tháng hoặc năm. Biểu đồ danh mục hiển thị tối đa sáu chú thích cho các lát chiếm từ 1,5% tổng giá trị. Chạm vào lát biểu đồ để xem chi tiết.
- **Bản đồ chi tiêu cá nhân.** Xem các địa điểm phát sinh chi tiêu qua ghim và cụm ghim trên bản đồ.
- **Bản đồ chi tiêu nhóm.** Xem lần lượt các khoản chi có vị trí ngay trong màn hình chi tiết nhóm, kèm tổng chi lũy kế và ghim theo danh mục. Có thể chọn xem theo tháng, năm hoặc toàn bộ.
- **Ngân sách.** Đặt hạn mức theo tuần, tháng hoặc năm, với chu kỳ lặp lại và cảnh báo khi vượt hạn mức.

### 🎮 5. Thành tích và cá nhân hóa

- **Chuỗi ghi chép.** Ghi lại giao dịch trong nhiều ngày liên tiếp để mở khóa huy hiệu và khung đại diện.
- **Daily Moments.** Lời chào và thông điệp thay đổi theo khung giờ và chi tiêu trong ngày.
- **Meme Rewind.** Xem lại tổng kết thu chi theo tháng và năm dưới dạng story.
- **Widget màn hình chính Android.** Xem lịch, khoảnh khắc hoặc số liệu thu chi. Widget thống kê 4×2 và 4×4 hiển thị ngày hiện tại và lên lịch làm mới vào nửa đêm theo giờ thiết bị.
- **Ngôn ngữ và tiền tệ.** Giao diện tiếng Việt hoặc tiếng Anh, hỗ trợ định dạng VND và USD.
- **Đội ngũ phát triển.** Trang giới thiệu trong tab Cá nhân ghi nhận các thành viên đóng góp và có liên kết đến kho mã và bản phát hành trên GitHub.

---

## 🔮 Lộ trình phát triển

- [x] 🤖 **Gợi ý danh mục từ ảnh** trên màn hình xem trước giao dịch.
- [x] 🧾 **Quét hóa đơn** bằng camera để gợi ý tổng tiền và danh mục.
- [x] ✨ **Tạo caption** bằng tiếng Việt và tiếng Anh.
- [ ] 🧠 **Cố vấn tài chính AI** đưa ra nhận xét về thói quen chi tiêu và nhắc vui khi vượt ngân sách.
- [ ] 🎙️ **Trợ lý tài chính đàm thoại** trả lời câu hỏi về chi tiêu và ngân sách còn lại.
- [ ] 🧩 **Widget tương tác** với thêm thao tác trên Android và hỗ trợ iOS.

---

## 🛠️ Công nghệ và kiến trúc

### Giao diện ứng dụng

- **Nền tảng** · [Flutter](https://flutter.dev/) và Dart, quản lý trạng thái bằng `Provider`.
- **Điều hướng** · Route đặt tên và bảng trượt từ dưới màn hình.
- **Hiển thị** · `CustomPainter`, `fl_chart`, `google_maps_flutter` và `cached_network_image`.
- **Chụp và xử lý ảnh, video** · `camera`, `image`, `video_player` và `video_thumbnail`.
- **Nhận diện trên thiết bị** · Google ML Kit đọc chữ trên hóa đơn, TensorFlow Lite gợi ý danh mục từ ảnh.
- **Widget Android** · `home_widget` và các widget provider của Android.

### Backend và dịch vụ đám mây

- **Tài khoản và dữ liệu** · Firebase Authentication và Cloud Firestore.
- **Ảnh và video giao dịch** · Dịch vụ tải lên Locket, dùng Cloudinary dự phòng.
- **Thông báo** · Firebase Cloud Messaging và `flutter_local_notifications`.

---

## 📂 Cấu trúc thư mục

```text
lib/
├── core/
│   ├── constants/       # Màu sắc, kích thước và mốc chuỗi
│   ├── extensions/      # Tiện ích bản địa hóa và ngày giờ
│   ├── routes/          # Tên route và bộ tạo route
│   ├── services/        # Giọng nói, vị trí và dịch vụ dùng chung
│   ├── theme/           # Giao diện ứng dụng và camera
│   └── utils/           # Định dạng tiền tệ và dữ liệu nhập
├── data/
│   ├── datasources/     # Nguồn dữ liệu từ xa và trên thiết bị
│   ├── models/          # Giao dịch, người dùng, ngân sách và nhóm
│   └── repositories/   # Truy xuất và lưu dữ liệu
├── features/
│   ├── auth/            # Đăng nhập, đăng ký và đặt lại mật khẩu
│   ├── budget/          # Hạn mức và chu kỳ ngân sách
│   ├── capture/         # Camera, Photobooth, quét hóa đơn và xem trước
│   ├── chat/            # Nhắn tin trực tiếp và theo nhóm
│   ├── feed/            # Bảng tin, cảm xúc và trả lời
│   ├── home/            # Trang chủ, lịch và Daily Moments
│   ├── profile/         # Hồ sơ, bạn bè, quỹ nhóm và cài đặt
│   ├── rewind/          # Tổng kết theo tháng và năm
│   ├── splash/          # Màn hình khởi động
│   └── stats/           # Biểu đồ và bản đồ chi tiêu
├── l10n/                # Bản dịch tiếng Việt và tiếng Anh
└── main.dart            # Điểm khởi chạy ứng dụng
```

---

## 💻 Cài đặt và chạy ứng dụng

### 1. Yêu cầu môi trường

- Flutter **3.41.0 trở lên** và Dart **3.11.0 trở lên**, theo phiên bản tối thiểu trong lockfile hiện tại.
- Android Studio và Android SDK để chạy Android, hoặc macOS và Xcode để chạy iOS.
- Thiết bị kết nối hoặc trình giả lập. Dùng thiết bị thật để thử camera và quét hóa đơn.

### 2. Cài đặt

```bash
git clone https://github.com/duyvinh09/meme-app.git
cd meme-app
flutter pub get
flutter gen-l10n
flutter run
```

### Bản đồ giao dịch trên Android

Sao chép [`.env.example.json`](./.env.example.json) thành `.env.json` ở thư mục gốc và điền `GOOGLE_MAPS_API_KEY`. Bật **Maps SDK for Android** và thanh toán cho dự án Google Cloud tương ứng. Giới hạn khóa theo package `com.duyvinh09.memeapp` và mã SHA-1 của chứng chỉ dùng để ký bản cài. Trên Windows, chạy `.\gradlew.bat signingReport` trong thư mục `android/` để lấy mã SHA-1 của bản debug.

Sau khi đổi khóa, chạy lại `flutter run --dart-define-from-file=.env.json` để Gradle cập nhật khóa trong Android Manifest.

---

## 📄 Bản quyền

Dự án được xây dựng với mục đích học tập, nghiên cứu và phát triển sản phẩm cá nhân.

*Phát triển với ❤️ bằng Flutter và Firebase.*
