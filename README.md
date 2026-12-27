# FK3VN 1.10.0

FK3VN bổ sung các tùy chọn tải video, tùy chỉnh giao diện và lọc nội dung cho Facebook trên iOS. Tác giả bản FK3VN là Kitsudo.

[Tải bản phát hành](https://github.com/HiuKitsudo/FK3VN/releases/latest) · [Mã nguồn](https://github.com/HiuKitsudo/FK3VN) · [Nhóm Telegram](https://t.me/jtisvietnamrepo)

## Chọn bản phù hợp

| Tệp | Dành cho |
| --- | --- |
| FK3VN-1.10.0-RootHide.deb | Môi trường RootHide |
| FK3VN-1.10.0-Rootless.deb | Môi trường Rootless |
| FK3VN.dylib | Bản ký riêng hoặc TrollFools, đã nhúng tài nguyên |

Dùng một bản cho mỗi ứng dụng. Mục tiêu là iOS 15 trở lên, arm64. Kho này chỉ phát hành tiện ích FK3VN. Chức năng thực tế tùy phiên bản iOS, trình phát, bố cục Facebook và các tiện ích cài cùng.

## Dùng FK3VN

Nhấn giữ thanh tab, logo Facebook hoặc nút cài đặt khoảng nửa giây. Trên các bản Facebook có menu tương thích, bạn cũng có thể chọn dòng **FK3VN** trong Menu.

- **Tải xuống** cho phép chọn chất lượng và theo dõi tiến độ tải video, Reels hoặc Story.
- **Video và ảnh** có phát trong nền, tự chuyển video, điều chỉnh HDR và ưu tiên đăng ảnh HD. Tự chuyển cần trình phát báo trạng thái và một danh sách có thể cuộn.
- **Bảng tin và quảng cáo**, **Ẩn nội dung**, **Bình luận** và **Thông báo** giúp chọn nội dung bạn muốn xem. Bộ lọc và chế độ xem tin ẩn danh phụ thuộc cách Facebook ghi nhận hoạt động.
- **Trang cá nhân**, **Tích xanh**, **Logo trang chủ** và **Phông và màu chữ** có vòng tròn chọn màu và mũi tên khôi phục từng mục. Thay đổi hồ sơ chỉ hiển thị trên máy của bạn.
- **Giao diện** có OLED, biểu tượng ứng dụng và cách mở liên kết. **Hiệu ứng kính** dùng Liquid Glass khi có sẵn và dùng nền mờ trên các phiên bản cũ.
- **Quản lý FK3VN** có dọn bộ nhớ đệm, kiểm tra cập nhật, xuất báo cáo và khôi phục cài đặt. Chỉ tự dọn khi Facebook hoạt động và không có tệp đang tải.
- **Thoát ứng dụng** yêu cầu xác nhận và chờ Facebook vào nền. Nếu hệ thống không hỗ trợ chuyển về màn hình chính, hãy đóng bằng trình chuyển đổi ứng dụng. Lưu bản nháp và chờ tải xong trước khi thoát.

## Cập nhật và quyền riêng tư

Mỗi 24 giờ khi Facebook hoạt động, FK3VN đọc GitHub Releases và tệp [FK3VN-version.json](FK3VN-version.json) công khai của kho này. Mở **Quản lý FK3VN → Kiểm tra cập nhật** để kiểm tra ngay. Chấm đỏ báo có phiên bản mới. Các nút tải chỉ xuất hiện khi bản phát hành đính kèm đúng tệp. Bạn tự chọn tệp, tải và cài đặt.

Trình kiểm tra gửi yêu cầu HTTPS tới GitHub, không kèm cookie Facebook, nội dung tải hoặc thông tin tài khoản. Báo cáo chẩn đoán gồm phiên bản, các lớp tìm thấy, bộ đếm và trạng thái tải. Bạn chọn nơi lưu hoặc chia sẻ.

## Biên dịch và kiểm tra

Dự án dùng Theos với SDK iOS 16.5. Chạy từng cấu hình trong một thư mục build riêng.

~~~sh
make -j6 all FINALPACKAGE=1 STANDALONE=1
make -j6 package FINALPACKAGE=1 THEOS_PACKAGE_SCHEME=roothide
make -j6 package FINALPACKAGE=1 THEOS_PACKAGE_SCHEME=rootless
~~~

~~~sh
python3 Tests/check_source.py
python3 Tests/check_menu.py
python3 Tests/check_release.py
cc -std=c11 -Wall -Wextra -Werror Tests/quality.c -o /tmp/fk3vn-quality && /tmp/fk3vn-quality
cc -std=c11 -Wall -Wextra -Werror Tests/policy.c -o /tmp/fk3vn-policy -lm && /tmp/fk3vn-policy
~~~

Các bài kiểm tra trên máy build không thay thế việc thử trên iPhone. Khi thử trên máy, kiểm tra cả sáng và tối, chọn và khôi phục màu, đóng mở lại menu, thử Hủy và Thoát, rồi kiểm tra bản cập nhật.

## Phát hành bản mới

Đồng bộ số phiên bản trong Makefile, control, Info.plist của hai bundle và FK3VN-version.json. Tạo GitHub Release công khai với tag vX.Y.Z và ghi nội dung thay đổi. Đính kèm FK3VN-X.Y.Z-RootHide.deb, FK3VN-X.Y.Z-Rootless.deb và FK3VN.dylib để có các nút tải trực tiếp. Nếu JSON ghi phiên bản cao hơn, FK3VN sẽ báo có bản mới ngay cả trước khi tệp được đính kèm.

## Ghi công và giấy phép

Cảm ơn [S. SHAJON và Facebook Plus](https://github.com/shajon-dev/Facebook-Plus), [LEM Mod](https://t.me/anhblue1102) và các tác giả của những thành phần đi kèm. Xem [GNU GPL v3.0](LICENSE), [ghi công](Plus/THIRD_PARTY_NOTICES.md) và [giấy phép fishhook](Plus/Core/fishhook/LICENSE).
