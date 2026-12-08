# TFT Helper - Set 19 (v5)

App bong bóng nổi hỗ trợ Đấu Trường Chân Lý. Chỉ gợi ý, người chơi tự thao tác. Không auto-click, không đọc bộ nhớ game, không gọi AI.

## Trạng thái dữ liệu

| File | Trạng thái | Nguồn |
|---|---|---|
| `comps_set19.json` | 5/10 bài | SeeMeta, trang best comps, cập nhật 8/12/2026, patch 19.1 |
| `champions_set19.json` | Trống | Chưa có giá và hệ đầy đủ |
| `traits_set19.json` | Trống | Chưa có mốc hệ đầy đủ |
| Danh sách lõi (augment) | Chưa có | Chưa có nguồn |

Lưu ý khi dùng dữ liệu comps:
- Mỗi bài trên trang có 9 tướng, không phải 8. JSON giữ đúng 9.
- Carry lấy theo tên bài. Đồ carry lấy từ dòng đồ đứng trước tên tướng trên trang.
- Bài "Choreographer Ahri & Alune" ghi kiểu "Standard" trên trang, không phải Fast 8. JSON đang để `reroll: false, level: 8` cho thống nhất, cần kiểm tra lại.
- Tier của Jazz Jinx khác giữa các trang của cùng SeeMeta (S trên trang best comps, A trên trang tier list). JSON dùng S.

Khi `champions_set19.json` trống, engine không có giá và hệ của tướng nên không tính được điểm mua tướng và mốc hệ. Phần chấm điểm đội hình vẫn chạy.

## Build APK bằng GitHub Actions
1. Đẩy thư mục này lên GitHub, nhánh `main`.
2. Tab **Actions** -> **Build APK** -> tải artifact `tft-helper-debug-apk`.
3. Cài `app-debug.apk` lên điện thoại (bật cài ứng dụng không rõ nguồn gốc).

Workflow chạy unit test trước rồi mới build APK.

## Cấp quyền khi chạy
1. Mở app -> **Bật bong bóng**.
2. Cấp **Hiển thị trên ứng dụng khác**, quay lại app và bấm lại.
3. Cho **Thông báo** và **Chụp màn hình**. Ảnh chỉ xử lý trong RAM, không lưu, không gửi đi.

## Hạn chế đã biết
- Vùng crop (SHOP, BOARD, TRAITS) và regex Vàng/Lv/Máu cần calibrate trên máy thật.
- Nhận diện icon hệ bằng OpenCV mới là stub.
- Số sao đọc từ OCR không chắc, mặc định 1 sao.
- Chưa build thử trên máy thật. Lần build đầu trên GitHub là lần kiểm tra thật.
