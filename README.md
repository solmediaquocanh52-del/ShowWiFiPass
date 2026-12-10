# ShowWiFiPass 1.0.1
Nút con mắt hiện/ẩn mật khẩu ở ô nhập Wi-Fi (iOS 14+). Có mục cấu hình trong Cài đặt.

## Mới ở 1.0.1: nút mắt ở mọi app
Bật công tắc **"Hiện nút mắt ở mọi app"** trong Cài đặt > ShowWiFiPass để gắn nút con mắt
vào mọi ô mật khẩu native (UITextField) trong mọi app: Facebook, Zalo, App Store...
- Mặc định tắt; app ngân hàng/ví điện tử luôn bị loại trừ, có ô nhập thêm bundle ID loại trừ.
- Ô nào app đã có sẵn nút mắt/nút xoá thì không gắn chồng.
- Rời ô nhập là mật khẩu tự ẩn lại. "Mặc định hiện mật khẩu" chỉ áp cho ô Wi-Fi.
- Không áp dụng cho ô nhập trên web (Safari/Chrome) hay bàn phím PIN tự chế.
- Bật/tắt công tắc xong nên đóng hẳn app đích rồi mở lại.

## Build (Theos)
    make package FINALPACKAGE=1                                  # rootful  -> iphoneos-arm
    make package FINALPACKAGE=1 THEOS_PACKAGE_SCHEME=rootless    # rootless -> iphoneos-arm64
    make package FINALPACKAGE=1 THEOS_PACKAGE_SCHEME=roothide    # roothide -> iphoneos-arm64e (cần fork roothide/theos)

Hoặc đẩy lên GitHub và chạy tab Actions -> tải artifact "debs".

## Debug nếu không thấy nút con mắt
Bật "Ghi log debug" trong cài đặt tweak, mở ô nhập pass Wi-Fi, xem log bằng Console/oslog
(lọc "ShowWiFiPass") để biết chuỗi class của ô mật khẩu, rồi chỉnh classLooksWiFi() trong Tweak.x.
Tạm thời có thể bật "Áp dụng mọi ô mật khẩu trong Cài đặt".
