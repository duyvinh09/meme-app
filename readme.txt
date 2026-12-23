MEME — AI-POWERED SOCIAL EXPENSE MANAGEMENT FOR GEN Z
Hướng dẫn cài đặt, cấu hình, triển khai và chạy chương trình
Bản nộp Capstone 1&2 | Nhóm C1SE.45

Meme là ứng dụng Flutter quản lý thu chi cá nhân và quỹ nhóm. Ứng dụng
lưu giao dịch kèm hình ảnh, hỗ trợ quét hóa đơn, xem thống kê và chia sẻ
khoảnh khắc. Hướng dẫn thực hành bên dưới dùng Windows PowerShell và
thiết bị Android. Repo GitHub của dự án là
https://github.com/duyvinh09/meme-app

1. CHUẨN BỊ MÔI TRƯỜNG

- Git để clone mã nguồn.
- Flutter SDK từ 3.41.0, với Dart đi kèm từ 3.11.0 theo pubspec.lock.
  Thêm thư mục bin của Flutter vào PATH.
- Android Studio, Android SDK, SDK Platform-Tools và Android SDK
  Command-line Tools. Dùng JDK 17 cho cấu hình Gradle của dự án.
  Cài các thành phần Android SDK và NDK mà Flutter hoặc Gradle yêu cầu
  khi build lần đầu.
- Điện thoại Android đã bật gỡ lỗi USB, hoặc máy ảo Android trong Device
  Manager. Dùng điện thoại thật để kiểm tra camera, quét hóa đơn và GPS.
- Node.js 22, npm và Firebase CLI chỉ cần khi triển khai Cloud Functions
  hoặc khởi tạo backend Firebase riêng.
- Kết nối mạng để tải dependency và sử dụng các tính năng gọi dịch vụ.

Kiểm tra Flutter và thiết bị trong PowerShell.

    flutter --version
    flutter doctor -v
    flutter doctor --android-licenses
    flutter devices

Android toolchain trong flutter doctor cần nhận đúng Android SDK và JDK.
Nếu máy có nhiều JDK, kiểm tra đường dẫn Java trong flutter doctor -v.
Repo đã chỉ định Gradle 8.14 trong cấu hình wrapper và dùng Android Gradle
Plugin 8.11.1. Flutter chuẩn bị các tệp wrapper và local.properties cần
thiết cho máy hiện tại khi chạy build Android.

2. LẤY MÃ NGUỒN VÀ CÀI DEPENDENCY

Clone từ GitHub vào thư mục làm việc, sau đó chạy lệnh tại thư mục chứa
pubspec.yaml. Nếu đã giải nén bản nộp, mở PowerShell tại thư mục gốc của
bản giải nén và bắt đầu từ flutter pub get.

    git clone https://github.com/duyvinh09/meme-app.git
    cd meme-app
    flutter pub get
    flutter gen-l10n

Dùng pubspec.lock đi kèm để resolve bộ phiên bản của dự án. Các model,
nhãn phân loại, dữ liệu địa điểm và tài nguyên Photobooth được đóng gói
từ assets/ khi build.

3. CẤU HÌNH ỨNG DỤNG

3.1. Backend Firebase có sẵn

Bản clone chứa lib/firebase_options.dart và
android/app/google-services.json. Hai tệp này kết nối bản Android với
Firebase đã định cấu hình cho đồ án. Với môi trường demo đã sẵn sàng,
chạy app từ mục 4 bằng tài khoản được nhóm cung cấp hoặc đăng ký một
tài khoản thử nghiệm. Khi triển khai một Firebase project mới, hoàn tất
mục 5 trước khi đăng ký tài khoản trên project đó.

3.2. Bản đồ và tạo caption từ ảnh

Có thể chạy app bằng cấu hình có sẵn và bỏ tham số .env.json. Để bật bản
đồ Android hoặc dùng endpoint caption khác, tạo .env.json tại thư mục
gốc. Đây là mẫu tối thiểu chỉ gồm hai trường tùy chọn.

    {
      "GOOGLE_MAPS_API_KEY": "",
      "MEME_CAPTION_URL": "https://memecap.phamngocvu3.workers.dev/generacaption"
    }

- GOOGLE_MAPS_API_KEY dùng cho Google Maps SDK for Android. Bật SDK và
  billing trên Google Cloud, sau đó giới hạn key theo package Android
  com.duyvinh09.memeapp và SHA-1 của chứng chỉ ký bản cài. Để lấy SHA-1,
  chạy một lượt flutter build apk --debug nếu clone mới chưa có wrapper,
  rồi chạy các lệnh sau từ thư mục gốc.

      Push-Location android
      .\gradlew.bat signingReport
      Pop-Location

- MEME_CAPTION_URL là địa chỉ HTTPS của dịch vụ caption mà Preview gọi.
  Có thể bỏ trường này để dùng endpoint mặc định trong source. App có
  gợi ý caption cục bộ khi dịch vụ ảnh không trả kết quả phù hợp.

3.3. Upload ảnh và video

Luồng đăng giao dịch thử Locket nếu môi trường đã được cấp cấu hình,
sau đó có đường dự phòng qua Cloudinary. Các trường Locket có mẫu trong
.env.example.json. Bản demo có thể để trống cấu hình Locket và dùng đường
Cloudinary có sẵn nếu dịch vụ đó còn hoạt động.

Khi triển khai Cloudinary riêng, tạo preset upload dành cho ứng dụng,
giới hạn định dạng và dung lượng theo nhu cầu, rồi đặt cloudName và
uploadPreset tại lib/core/constants/cloudinary_constants.dart trước khi
build lại. Source hiện gửi multipart upload với preset unsigned.

.env.json được dùng để truyền cấu hình vào bản build. Cất thông tin đăng
nhập dịch vụ, khóa riêng và khóa API phía server bên ngoài bản nộp và
APK. Bản nộp dùng tệp cấu hình mẫu với giá trị phù hợp để chia sẻ.

4. CHẠY ỨNG DỤNG VÀ BUILD APK

Từ thư mục chứa pubspec.yaml, chọn một trong hai lệnh chạy sau.

    flutter run
    flutter run --dart-define-from-file=.env.json

Lệnh thứ hai dùng khi đã tạo .env.json. Nếu có nhiều thiết bị, dùng
flutter devices để lấy ID rồi thêm -d DEVICE_ID vào lệnh flutter run.
Cấp quyền camera, microphone, vị trí và thông báo khi kiểm tra tính năng
tương ứng. Chạy lại lệnh sau khi đổi cấu hình .env.json.

Để tạo APK release trên Windows, dùng lệnh phù hợp với cấu hình đã chọn.

    flutter build apk --release
    flutter build apk --release --dart-define-from-file=.env.json

Kết quả nằm tại build/app/outputs/flutter-apk/app-release.apk. Có thể chép
APK sang điện thoại Android hoặc cài qua adb.

    adb install -r build/app/outputs/flutter-apk/app-release.apk

Phiên bản Android được lấy từ trường version trong pubspec.yaml. Cấu
hình release trong repo hiện dùng debug signing để chạy và demo. Khi phát
hành chính thức, cấu hình keystore phát hành và cập nhật SHA-1 đã giới
hạn trong cấu hình Maps tương ứng với chứng chỉ phát hành.

5. TRIỂN KHAI FIREBASE RIÊNG

Mục này dành cho người có quyền quản trị Firebase project dùng để triển
khai. Dùng một project thử nghiệm riêng khi kiểm tra bản clone.

a) Tạo project trong Firebase Console. Bật Authentication với phương
   thức Email/Password và tạo Cloud Firestore ở chế độ Native. Đăng ký
   ứng dụng Android với package com.duyvinh09.memeapp.

b) Cài CLI và kết nối app với project đã chọn. Nhập Project ID thực tế
   khi PowerShell hỏi. Chạy lệnh trong thư mục gốc.

    npm install -g firebase-tools
    firebase login
    dart pub global activate flutterfire_cli
    $memeFirebaseProject = Read-Host 'Firebase Project ID'
    dart pub global run flutterfire_cli:flutterfire configure --project="$memeFirebaseProject" --platforms=android

   Kiểm tra lib/firebase_options.dart và android/app/google-services.json
   đều trỏ tới cùng project. Khi cần, tải google-services.json của ứng
   dụng Android từ Project settings và đặt lại vào android/app/.

c) Triển khai firestore.rules qua firebase.json và cài dependencies
   của backend.

    firebase deploy --only firestore:rules --project "$memeFirebaseProject"
    npm ci --prefix functions

d) Chạy bước khởi tạo chỉ mục username trước khi đăng ký từ app. Cài
   Google Cloud CLI, đăng nhập bằng tài khoản có quyền đọc và ghi
   Firestore trên project đã chọn, rồi chạy các lệnh sau.

    gcloud auth application-default login
    node functions/scripts/backfill-usernames.js "$memeFirebaseProject"

   Script xử lý chỉ mục từ dữ liệu hồ sơ hiện có và tạo document
   usernameClaims/ready. Kiểm tra document có complete = true trong
   Firebase Console. Màn hình đăng ký dùng trạng thái này để bật luồng
   giữ username duy nhất.

e) Triển khai Cloud Functions cho thông báo và các sự kiện của backend.
   Project cần gói Blaze để deploy Cloud Functions.

    firebase deploy --only functions --project "$memeFirebaseProject"

   Preview hiện dùng dịch vụ caption HTTPS ở mục 3.2. Nếu môi trường có
   gọi riêng callable suggestCaption của Cloud Functions, thiết lập các
   biến GROQ_API_KEY_001, GROQ_API_KEY_002, ... ở phía Functions. Mẫu tên
   biến nằm trong functions/.env.example. Khóa này chỉ dùng phía server.

f) Quay lại mục 4, build và chạy app với cấu hình Firebase vừa tạo.
   Nếu Firestore yêu cầu index cho một truy vấn, mở liên kết tạo index
   trong thông báo lỗi và tạo trên đúng project. Chờ index ở trạng thái
   sẵn sàng rồi kiểm tra lại chức năng.

6. KIỂM TRA SAU KHI CÀI VÀ ĐÓNG GÓI SOURCE

- Đăng ký bằng email thử nghiệm, đăng nhập lại và lưu một khoản chi
  không có ảnh. Kiểm tra khoản chi xuất hiện trong lịch sử.
- Đăng một khoản chi có ảnh, chờ tải xong rồi mở lại giao dịch. Thử chụp
  hóa đơn trên thiết bị thật và kiểm tra số tiền gợi ý trước khi lưu.
- Nếu đã cấu hình Maps, mở bản đồ chi tiêu và kiểm tra các giao dịch
  có vị trí. Nếu đã deploy Cloud Functions, dùng hai tài khoản thử để
  kiểm tra thông báo cho một tin nhắn hoặc yêu cầu kết bạn.
- Có thể chạy flutter analyze và flutter test tại thư mục gốc để kiểm
  tra source trước khi bàn giao.

Bản nộp Source code được đóng gói từ bản clone GitHub của đúng commit
đã chốt. Đưa readme.txt lên cùng commit hoặc nhánh bàn giao trước khi
clone để kiểm tra. Khi tạo bản sao để nén, giữ source, assets, các tệp
khóa phiên bản dependency, Firebase Rules và tệp cấu hình mẫu. Loại các
thư mục .git, .dart_tool, build, android/build, android/.gradle và
functions/node_modules khỏi bản sao. Repo đang theo dõi một số tệp sinh
ra trong android/build và functions/node_modules, nên vẫn cần loại hai
thư mục này dù clone mới. Giữ functions/package.json và
functions/package-lock.json để có thể khôi phục dependencies bằng npm ci.

Loại .env.json, tệp chứa thông tin xác thực, keystore, android/local.properties
và file APK khỏi gói source. Dùng WinRAR để nén bản sao thành .rar.
Mở file .rar kiểm tra readme.txt nằm cùng cấp với pubspec.yaml trong
thư mục gốc của dự án trước khi nộp.

Tài liệu kỹ thuật tham khảo

Flutter Android build    https://docs.flutter.dev/deployment/android
Firebase cho Flutter     https://firebase.google.com/docs/flutter/setup
Triển khai Functions     https://firebase.google.com/docs/functions/get-started
Google Cloud ADC         https://docs.cloud.google.com/docs/authentication/set-up-adc-local-dev-environment
