# Review cải thiện dự án FPTU Student Simulator, 2026-11-17

Bản tổng hợp cho chủ dự án, gộp từ chín bản review trong `.claude/reviews/2026-11-17/`: đồ họa, thế giới mở, cảm giác điều khiển, nhiệm vụ cốt truyện, giao diện, âm thanh, các màn học, kỹ thuật, game tham khảo.

- Mục 1 đến 3 đủ để chọn gói làm tiếp. Mục 4 đến 8 là phần tra cứu.
- **Tác động** chấm 1 đến 5 theo mức người chơi cảm nhận được. **Công sức**: S là dưới một ngày công của agent, M là 1 đến 3 ngày, L là nhiều hơn.
- Cả chín bản chỉ đọc code, chưa ai chạy game. Sau đó có thêm một lượt soi bằng 144 ảnh chụp thật cho đồ họa và giao diện: xem mục 3b, nó đổi thứ tự ưu tiên ở ba chỗ. Chỗ reviewer ghi "suy ra" hay "chưa chắc" thì bản này giữ nguyên mức đó (xem mục 8).

## 1. Tóm tắt

- **Đang tốt:** nhiệm vụ cốt truyện và cảnh phim. Mỗi nhiệm vụ có nét riêng, cứ 15-20 giây có cái mới, cảnh phim ngắn và có miếng hài, thua thì đánh lại từ đợt đang dở. Lớp "đòn trúng", camera đi bộ, đèn đường đêm, đám đông ba tầng, tự lưu theo cảnh và "Giảm hù dọa" nên giữ nguyên.
- **Đang yếu:** những thứ nằm quanh nhiệm vụ.
  1. Đường dài không có gì: 10 chặng, 39,5 km giữa BE6 và các cột sáng, ước tính 20-30 phút, khoảng một phần ba lần chơi đầu.
  2. Đi tự do thiếu chỉ đường: mục tiêu xa tới 5,5 km mà chỉ có một cột hồng cao 5 m và một chấm radar không ghi khoảng cách.
  3. Thế giới mở chưa có vòng chơi: Cóc Vàng kiếm ở một chỗ, không tiêu được ở đâu; 9 việc phụ dồn trong 400 m và không hiện trên bản đồ; quanh BE6 chưa có trò nghịch nào.
  4. Phố đêm thiếu hồn: 50 trên 84 cảnh truyện là ban đêm, nhưng không có neon, cửa sổ sáng đều nhau, 2.578 nhà phố chung 3 mặt tiền.
  5. Phím trong trận đánh có lúc "lờ" người chơi; cửa sổ phản đòn hẹp so với tín hiệu.
  6. Thiếu cài đặt PC cơ bản; màn 144 Hz của bạn có thể đang giật vì game chạy vật lý ở 60 Hz.
  7. Thế giới im lặng: không tiếng bước chân, tiếng phố; xe cộ và hệ truy nã không có âm thanh.
  8. Các màn học thua bản trong cốt truyện một thế hệ, và Kết F phụ thuộc vào chúng mà game không nói.
- Phần lớn việc đáng làm nhất là việc nhỏ. Hai việc lớn cần bạn duyệt trước: "ban ngày tự do" có lớp học cho phần thưởng, và phiên kỷ luật chơi được.

## 2. 15 việc đáng làm nhất

Xếp theo tác động so với công sức. "N bản cùng nêu" nghĩa là các reviewer tự tìm ra độc lập.

| # | Việc | Người chơi được gì | Tác động | Công sức | Gói | Ai nêu |
|---|---|---|---|---|---|---|
| 1 | Chỉ đường tới cột hồng khi đi tự do: khoảng cách, mũi tên mép màn hình, tia sáng cao 60-80 m | Luôn biết đi đâu, còn bao xa | 5 | S (đường GPS: M) | 1 | 3 bản cùng nêu: giao diện, nhiệm vụ, thế giới mở |
| 2 | Gọi xe ôm, xe buýt để bỏ qua chặng đã đi | Bớt 20-30 phút giữ [W] | 5 | S | 1 | 3 bản cùng nêu: nhiệm vụ, giao diện, thế giới mở |
| 3 | Sửa phím trong trận đánh (Space, click, lăn né khi cầm súng), thêm tín hiệu phản đòn | Bấm là ăn | 4 | S | 0 | cảm giác điều khiển |
| 4 | Thẻ hạng không tự đóng, ghi hạng kế cần gì; thẻ thua có mẹo và nút sang Chế độ Dễ | Thắng thấy vui, kẹt có lối ra | 4 | S | 0 | 2 bản cùng nêu: nhiệm vụ, giao diện |
| 5 | Cài đặt PC: độ nhạy chuột, giới hạn 60 khung hình, V-Sync, độ phân giải 3D, độ rung và chớp, chia tab | Hợp chuột và touchpad, máy mát, hết giật ở 144 Hz | 4 | S | 2 | 4 bản cùng nêu: giao diện, kỹ thuật, đồ họa, cảm giác điều khiển |
| 6 | Tạm dừng, thoát, lưu an toàn | Không mất cú đấm đầu, không mất tiến độ oan | 4 | S | 0 | 2 bản cùng nêu: giao diện, kỹ thuật |
| 7 | Thẻ tải khi vào thế giới mở | Hết cảnh màn hình đứng 4-8 giây (ước tính), 10-15 lần mỗi lượt chơi | 4 | S | 1 | 2 bản cùng nêu: giao diện, kỹ thuật |
| 8 | Âm thanh nhanh: tiếng đòn và súng đổi cao độ, cân âm lượng nhạc, bước chân, tiếng cho sao truy nã và thẻ thua | Đánh "đã tai", khỏi chỉnh loa giữa các nhiệm vụ | 4 | S mỗi việc | 3 | âm thanh |
| 9 | Việc phụ hiện trên bản đồ và điện thoại, chơi được ở KHÁM PHÁ CAMPUS và sau kết, có trả Cóc Vàng | Nội dung hay nhất của thế giới mở hết bị giấu | 5 | S đến M | 6 | 2 bản cùng nêu: thế giới mở, giao diện |
| 10 | Checkpoint ở bốn chỗ chơi lại tốn nhất, gồm màn đua Ngày 0 | Thua không phải làm lại 3-5 phút | 4 | S mỗi chỗ | 7 | 3 bản cùng nêu: nhiệm vụ, giao diện, màn học |
| 11 | Đêm có biển neon và cửa sổ sáng lẫn lộn | Phố đêm ra chất Vice City | 5 | S đến M | 5 | đồ họa (game tham khảo cũng nhắc) |
| 12 | Xe đi tự do: đường cong lái theo tốc độ, vạch tốc độ, "SÁT NÚT" ngoài Màn 1 | Xe gọn trong phố, đầm khi nhanh | 4 | S | 4 | cảm giác điều khiển |
| 13 | "Sổ tay nghịch ngợm" cho BE6 và một trang hoàn thành | Đúng điều bạn gọi tên: "nhiều trò nghịch" | 5 | M (trang hoàn thành: S) | 6 | 2 bản cùng nêu: thế giới mở, game tham khảo |
| 14 | Động tác khi chơi lấy từ 89 clip CC0 có sẵn, súng trước | Đánh và bắn đẹp như trong cảnh phim | 5 | M (đủ ba đợt: L) | 4 | cảm giác điều khiển |
| 15 | Hiện luật Kết F trong game; hạng màn học cho một phần thưởng nhỏ | Biết có kết thứ sáu và cần gì | 4 | S | 7, 8 | 4 bản cùng nêu: màn học, nhiệm vụ, thế giới mở, game tham khảo |

Sát ngay sau: tiếng nền thành phố (5, M), mặt tiền nhà phố đa dạng (5, M), vòng kiếm và tiêu Cóc Vàng (5, M), và việc lớn nhất là "ban ngày tự do" (5, L, cần bạn duyệt).

## 3. Các gói đề xuất

Tên trong ngoặc là reviewer đã nêu. Số ngày là người biên tập cộng từ mức S, M, L của reviewer, chưa ai đo. Bằng chứng `path:line` nằm ở mục 4.

### Gói 0: lỗi rõ ràng, sửa nhanh

- **Phím và đánh nhau** (cảm giác điều khiển): Space thành nhảy khi lăn né còn hồi; cầm súng không lăn được; click lúc đang lăn hoặc dính đòn bị bỏ; cửa sổ phản đòn 0,2 giây không có tín hiệu (nới 0,3 ở Thường, 0,4 ở Dễ, thêm viền vàng và tiếng tick); đi ngang, đi lùi và đi rón rén phát sai clip.
- **Màn coi thi Ngày 0** (giao diện, màn học): [S] vừa đi lùi vừa chụp ảnh, lùi cạnh bàn là mất 1 trong 8 ảnh.
- **Tạm dừng, thoát, lưu** (giao diện, kỹ thuật): tiếp tục chơi không bắt lại chuột; "THOÁT GAME" không hỏi lại và bỏ qua tự lưu; file lưu ghi đè trực tiếp nên cúp điện lúc ghi là hỏng; TUA VỀ lần hai ghi đè bản sao lưu của lần một; file hỏng thì TIẾP TỤC biến mất không giải thích.
- **Thẻ và chữ**: thẻ hạng tự đóng sau 2,5 giây, thẻ thua không nhắc Chế độ Dễ (giao diện, nhiệm vụ); lời thoại Kết D sai khi đã nhận vali (nhiệm vụ); email đình chỉ bị đóng dấu đè trước khi kịp đọc (giao diện); emoji sót ở Màn 4 và Màn 5 (màn học); cài đặt "Vệt sáng" không làm gì (đồ họa, giao diện); nhãn phiên bản cũ, nút chết "CHỌN MÀN [M]", chú giải bản đồ sai chế độ (giao diện, kỹ thuật).
- **Âm thanh** (âm thanh): bốn nguồn phát nằm ngoài thanh Hiệu ứng; cảnh hù có thể ghi đè mức Nhạc bạn vừa kéo.
- **Phía phát triển** (kỹ thuật): test để lại thư mục `test_wc_*` và ghi đè log trong thư mục người dùng thật; file `.import` báo "modified" giả.

Được gì: hết chỗ bấm mà không ăn, không mất tiến độ oan. Công sức: mọi mục là S, cả gói ước 3-5 ngày. Rủi ro: sửa phím và phản đòn làm trận đánh dễ hơn một chút, cần chạy lại hai bộ mô phỏng. Bạn quyết: không có gì về khẩu vị.

### Gói 1: chỉ đường và bớt đường dài

- Dòng mục tiêu có khoảng cách, mũi tên mép màn hình, cột hồng thành tia cao 60-80 m; bỏ tuyến BE6 tới FPTU cố định trên radar và số đo "Cổng FPTU" (giao diện).
- Đường GPS trên mặt đường tới mục tiêu, dùng lại `RouteGuide` của các nhiệm vụ (giao diện, nhiệm vụ).
- Bỏ qua chặng đường: giữ [T] gọi xe ôm tới cột hồng khi đã đi đường đó một lần (nhiệm vụ); nút "Gọi xe về BE6" trên điện thoại (giao diện); xe buýt giữa các trạm đã qua, 10 Cóc Vàng (thế giới mở).
- Thẻ tải có một dòng mẹo (giao diện, kỹ thuật).
- Bản đồ [M] phóng và trượt được, đặt được điểm đến, hiện việc phụ và tên địa điểm (giao diện, thế giới mở).
- Dọn HUD: ẩn FPS, dải phím tự mờ, mục tiêu to hơn (giao diện).

Được gì: biết đi đâu, và được chọn giữa chạy xe với đi ngay. Công sức: bốn việc S (ước 2-3 ngày) và hai việc M (đường GPS, bản đồ). Rủi ro: đường OSM có thể không nối khít; bỏ qua đường thì ít gặp việc phụ, nên để tùy chọn. Bạn quyết: dùng kiểu đi nhanh nào (xe ôm, nút điện thoại, xe buýt).

### Gói 2: cài đặt và độ mượt trên máy thật

- Bảng "CÀI ĐẶT" bốn tab: Hiển thị, Âm thanh, Điều khiển, Lối chơi (giao diện).
- Độ nhạy chuột và đảo trục Y (giao diện, cảm giác điều khiển); độ rung và chớp 0-100 %, một phím thay chuột giữa cho vòng chọn vũ khí, tắt được giới hạn 10 giây ở ba lựa chọn lớn (giao diện).
- Giới hạn khung hình, mặc định 60, và V-Sync (đồng bộ với tần số màn hình) (giao diện, kỹ thuật).
- "Độ phân giải 3D" 50-100 %: dựng cảnh 3D nhỏ hơn rồi phóng lên, HUD vẫn nét (đồ họa, giao diện, kỹ thuật).
- Viền đen ở màn 16:10: máy bạn là 1920x1200, game giữ tỉ lệ 16:9 (giao diện, kỹ thuật).
- Giật ở 144 Hz: nhân vật và xe chỉ đổi vị trí 60 lần mỗi giây. Bước nhỏ là giới hạn 60 khung hình; bước thật là thử "nội suy vật lý" (engine làm mượt vị trí giữa hai bước vật lý) (kỹ thuật).
- Đo đạc: bảng F3 hiện thời gian từng khung hình, nhật ký ghi mọi khung trên 33 ms, một chuyến chạy đo BE6 tới campus (kỹ thuật).
- Mức THẤP hạ thật và tự chọn mức ở lần chạy đầu; làm nóng shader lần đầu trên máy khác; giữ thế giới mở trong bộ nhớ thay vì dựng lại (kỹ thuật).

Được gì: game hợp máy, mát máy, mượt hơn khi chạy xe. Công sức: phần cài đặt 1-2 ngày (theo bản giao diện); đo đạc 1-3 ngày; nội suy và giữ thế giới sống là hai việc M. Rủi ro: tỉ lệ "expand" có thể lộ bố cục chỉ hợp 16:9; nội suy để lại vệt nếu sót một lần dịch chuyển tức thời. Bạn quyết: nhìn thử 144 Hz có và không có giới hạn 60 (việc này cần mắt người).

### Gói 3: âm thanh

- Tiếng đòn và súng đổi nhẹ cao độ mỗi lần phát, đòn sau cao hơn đòn trước (S).
- Cân nhạc về -14 LUFS (đơn vị đo độ to cảm nhận); nhạc của bạn đang lệch nhau tới 22 LU (S).
- Tiếng bước chân theo bề mặt (S). Tiếng cho sao truy nã, còi tuýt của bảo vệ, dấu "BỊ TÓM!", thẻ thua, lựa chọn lớn, điện thoại (S đến M).
- Tiếng nền theo khu và giờ, tiếng máy xe gần, xe bị chặn thì bấm còi (M; bản thế giới mở cũng đề xuất còi).
- Radio trên xe ghép từ nhạc bạn đã có; nhạc sáng lên theo mức truy nã (M; bản game tham khảo cũng đề xuất).
- Trò đùa âm thanh trong thế giới: karaoke loa kẹo kéo ở sân BE6, loa rao hàng "tiếng Việt giả", trống trường (M).
- Dọn đường trộn âm và nâng chất tiếng tổng hợp (hai việc M).

Được gì: thế giới có tiếng, đòn đánh bớt "máy", nhạc đều tay. Công sức: bốn việc S (ước 3-4 ngày), năm việc M. Rủi ro: tiếng nền tổng hợp dở thì tệ hơn im lặng, làm lớp chắc ăn trước. Bạn quyết: đi bộ tự do còn giữ bài nhạc không; có tải gói âm thanh CC0 không; số phận đoạn bolero tổng hợp của loa kẹo kéo.

### Gói 4: cảm giác đánh và lái

- Đường cong lái theo tốc độ thật cho xe đi tự do (S); vạch tốc độ, "SÁT NÚT x3" khi đi tự do và rượt đuổi (S); nhìn quanh bằng chuột khi ngồi xe (S đến M).
- Súng: độ nhạy theo mức phóng khi ngắm, trúng đầu hạ ngay, tâm ngắm nở, trượt vào chỗ nấp (S).
- Cận chiến đa dạng: bộ đếm chuỗi, đòn kết thúc kẻ đang nằm, đòn kết thúc theo vật gần đó có đánh dấu một màu, ba kiểu địch mới (M; cảm giác điều khiển, game tham khảo).
- Động tác khi chơi từ thư viện 89 clip CC0 mà hiện chỉ cảnh phim dùng: súng, rồi đấm móc và phản ứng trúng đòn, rồi gậy và kiếm (M đến L).
- Đòn đầu tự lao tới mục tiêu đã khóa; lăn dậy sau khi bị quật ngã; trèo, trượt; ngã văng hài khi tông trực diện (S đến M mỗi việc).

Được gì: xe, đấm, súng chắc tay và đỡ lặp. Công sức: năm việc S, một việc S đến M, ba việc M, một việc M đến L. Rủi ro: mọi thay đổi cân bằng phải chạy lại bot ở cả hai độ khó; đường cong lái đổi nhịp đua phụ. Bạn quyết: không bắt buộc; nên xem thử clip thư viện trên nhân vật trước khi làm cả ba đợt.

### Gói 5: ban đêm và đường phố có hồn (đồ họa)

- Lớp phát sáng ban đêm: biển hiệu sáng theo màu riêng, cửa sổ sáng lẫn lộn, đèn đỏ nóc nhà cao tầng (S đến M). **Mục này mở lại việc bạn đã bỏ ngày 2026-10-23 (VC-3) để tiết kiệm quota.** Reviewer nêu lại vì 50 trên 84 cảnh truyện là ban đêm, bạn đã xin lại đèn đêm ngày 10-26, đã chê game xấu ngày 10-29, và lần này không giới hạn token.
- Mặt tiền nhà phố: 8 mặt tiền thay cho 3, vẽ lúc mở cửa, tường hông riêng, nhuộm màu từng nhà (M).
- Lớp đường phố: vỉa hè lát (S); biển hộp, mái hiên, dây điện trên cao (M); xe đỗ, ghế nhựa, hàng rong (M).
- Sương ban ngày kéo gần và vành "đường chân trời" (S); trời có mây, sao, trăng (S đến M).
- Đám đông: kiểu người đường phố, mặt "bẩn bựa" hơn, bóng tròn dưới chân (M).
- "Đêm mưa": đường ướt, vệt đèn phản chiếu (M). Tòa BE6 dựng riêng có sảnh và sân chơi (M). Xe chở hàng cồng kềnh, thêm dáng xe (M).

Được gì: con đường chạy suốt 5,5 km hết lặp, đêm ra đúng chất đã chọn. Công sức: năm việc S hoặc S đến M, bảy việc M. Rủi ro: không ai chỉnh bằng mắt được, nên reviewer đề xuất một phím thử để bạn bấm đổi giữa 2-3 bộ thông số; đồ mới phải né các điểm quay phim, riêng BE6 phải nướng lại vị trí cảnh phim. Bạn quyết: mở lại VC-3 và phần sơn xe của VC-6; tải thêm thân người Quaternius và Kenney "Car Kit".

### Gói 6: vòng chơi thế giới mở

- Việc phụ hiện trên bản đồ, có tab "Việc phụ", chơi được ở KHÁM PHÁ CAMPUS và sau kết, thêm điểm ở hai đầu bản đồ (thế giới mở, giao diện).
- Cóc Vàng có nguồn (hạng việc phụ, thẻ hạng, trò nghịch) và chỗ tiêu: quán ăn đường phố, tiệm sửa xe, vé xe buýt, vài bộ đồ (thế giới mở; game tham khảo và màn học cùng nêu quán ăn).
- Một trang hoàn thành trên điện thoại có phần trăm (thế giới mở, game tham khảo).
- "Sổ tay nghịch ngợm", tối đa 24 trò, trang BE6 trước: "Loa phường", "Bấm còi nửa đêm", "Tắm hồ bơi chung cư", "Bấm hết các tầng", "Bấm chuông rồi chạy" (thế giới mở, game tham khảo; âm thanh góp trò đùa bằng tiếng).
- Thế giới phản ứng: người đi đường bình luận, mách bảo vệ, quay clip; xe bấm còi; thang truy nã mỗi sao thêm một kiểu người đuổi và có lối thoát (thế giới mở, game tham khảo).
- Đồ sưu tầm: 30 "thẻ sinh viên thất lạc"; 8 chuyện bên đường vui hoặc thân thiện; thêm emote (thế giới mở, game tham khảo).

Được gì: lý do mở lại game sau khi hết truyện, BE6 thành sân chơi. Công sức: theo thứ tự của bản thế giới mở, bốn đợt khoảng 2, 3, 3, 3 ngày. Rủi ro: phình phạm vi; nâng cấp xe làm lệch hạng đua phụ. Bạn quyết: có làm kinh tế Cóc Vàng không. Hai bản bất đồng: bản thế giới mở xếp nó số 1, bản nhiệm vụ cho rằng kinh tế và cửa hàng là quá lớn cho một truyện 2 giờ.

### Gói 7: nhịp cốt truyện và phần thưởng

- Checkpoint ở bốn chỗ: gõ phím Ngày 5, rượt Mũ Đỏ Ngày 1, các trùm đánh lại từ đầy máu, màn đua Ngày 0 (nhiệm vụ, giao diện, màn học).
- Dạy cơ chế mới an toàn: ba bài khởi động 30-45 giây bỏ qua được cho võ, súng, xe nâng (nhiệm vụ).
- Móc câu trong 10 phút đầu: đoạn mở 15-25 giây cắt từ cảnh có sẵn rồi "7 NGÀY TRƯỚC" (giao diện).
- Luật Kết F hiện trong game (màn học); dòng "Vì sao" cho mọi kết (nhiệm vụ).
- Phiên kỷ luật chơi được: đưa đúng bằng chứng để bẻ từng lập luận của phía Lọ (nhiệm vụ, M).
- Lựa chọn được thế giới nhớ; thẻ hạng mở bằng "QUA MÔN!"; nút bỏ qua sau 5 lần thua; thang máy giữa các tầng Ngày 7; cuộc gọi lúc chạy xe (nhiệm vụ).
- **Việc lớn nhất, cần bạn duyệt trước: "ban ngày tự do".** Sau cảnh buổi sáng có một khung ban ngày: đi học (một màn học, qua thì được phần thưởng nhỏ và tính cho Kết F), đi chơi với một đồng minh, hoặc ngủ tới tối. Bốn bản đi tới nó từ bốn phía: nhiệm vụ, màn học, thế giới mở, game tham khảo. **Rủi ro chuyển đổi bản lưu:** thêm cảnh vào chuỗi truyện thì bản lưu cũ cần mục chuyển đổi và CHỌN CẢNH phải biết cảnh mới.

Được gì: bớt chơi lại oan, hiểu vì sao ra kết này, một tuần có nhịp ngày và đêm. Công sức: các phần nhỏ là S; phiên kỷ luật M; ban ngày tự do L (bản nhiệm vụ có phương án rẻ hơn, M). Rủi ro: checkpoint làm Thường dễ đi; phiên kỷ luật không được đụng các cảnh phim vừa duyệt. Bạn quyết: ban ngày tự do; Kết B có cần "từ chối vali" không; "Số lạ" có lộ mặt không.

### Gói 8: các màn học

| Màn | Kết luận của bản màn học | Làm gì |
|---|---|---|
| Màn 1, đua tới trường | Đánh bóng | Ba chặng có checkpoint, xe thật 120 km/h có nitro, 10 giây khởi động |
| Màn 2, bãi xe và chạy lên lớp | Bỏ phần giành chỗ đỗ | Giữ đoạn chạy làm sự kiện "trễ học" 40 giây |
| Màn 3, Roll call FAP | Làm lại | Lớp học kiểu WarioWare, 12 yêu cầu 3-4 giây |
| Màn 4, Vovinam | Làm lại | Võ đường dạy đúng hệ đánh thật của game |
| Màn 5, căn tin | Đánh bóng | Khay công bằng, ba đơn cùng lúc, cửa hàng tiêu Cóc Vàng |
| Màn 6, Capstone | Giữ, thêm chút | Chọn 1 trong 3 thẻ nâng cấp, từ có ký hiệu, Chế độ Dễ |
| Extra, coi thi EOS | Đánh bóng ngay, làm lại sau | Sửa phím, Chế độ Dễ, cú bắt quả tang có lực; sau đó năm "ca thi" |
| KHÁM PHÁ CAMPUS | Giữ làm sân tập | Mục đích của màn học chuyển vào truyện |

- Gộp vào thế giới truyện thành lớp học năm cấp, mỗi cấp một phần thưởng nhỏ (nối với "ban ngày tự do" của Gói 7).
- Một vỏ chung: thẻ hạng kiểu cốt truyện, Chế độ Dễ, công thức "đòn trúng".

Được gì: màn học hết là bản cũ của thứ đã chơi trong truyện. Công sức: sửa nhanh Extra là S; mỗi màn làm lại là M (Vovinam M đến L); khung lớp học là L. Rủi ro: phần thưởng đụng các con số cận chiến đã cân. Bạn quyết: bỏ phần giành chỗ đỗ của Màn 2; đổi luật Kết F sang "cấp 3 trở lên ở mọi lớp".

## 3b. Bổ sung sau khi xem ảnh thật

Sau khi viết các mục trên, bạn cho phép chụp ảnh trong game. Một agent đã chụp 144 ảnh (1600x900, mức đồ họa cao nhất), rồi reviewer đồ họa và reviewer giao diện soi lại bằng ảnh. Ảnh nằm ở `docs/shots/2026-11-17/` (không đưa vào git): `manifest.md` mô tả từng ảnh, thư mục `sheets/` có 18 tấm ghép để xem nhanh. Hai bản bổ sung gốc là `graphics_visual.md` và `ux_visual.md` trong `.claude/reviews/2026-11-17/`. Chụp lại bằng `bash tools/shots/run.sh`.

**Ảnh xác nhận gần hết các phát hiện từ code.** Không phát hiện nào bị lật hẳn. Nhưng ảnh làm đổi thứ tự ưu tiên ở ba chỗ.

### Ba thay đổi về ưu tiên

1. **HUD đè lên nhau khi làm nhiệm vụ: thành lỗi giao diện số 1** (tác động 5, công sức S, thêm vào Gói 0). Bản review qua code đã đánh giá nhẹ chỗ này.
   - Bảng tên nhiệm vụ che thanh máu của trùm và cắt đôi dòng hướng dẫn phím (`story_07`, `story_11`, `story_20`).
   - Góc trên phải bị dồn: dòng ngày, mục tiêu, tin nhắn điện thoại và ô vũ khí chồng lên nhau (`ui_17`, `ui_27`); ô đếm ngược Ngày 7 che ô vũ khí (`story_19` tới `story_23`).
   - Lớp HUD của đi tự do vẫn bật trong nhiệm vụ: mục tiêu vẫn ghi "tới cột sáng, bấm [E]", dải phím ghi "[Ctrl] đi bộ" trong khi nhiệm vụ bảo "NÚP [Ctrl]" (`story_04`, `story_06`).
   - Bảng radio che chữ đầu của lời nhắc nhiệm vụ (`story_09`, `story_14`); bảng tạm dừng tràn khỏi màn hình khi mở phần điều khiển (`ui_10`).
   - Nguyên nhân chung: mỗi lớp HUD tự đặt ở vị trí cố định. Cách sửa gốc là một chỗ duy nhất chia ô HUD, nhiệm vụ được ưu tiên hơn đi tự do.
2. **Ban đêm phải nhìn thấy được trước đã, rồi mới tới neon** (tác động 5, công sức S, lên đầu Gói 5). Trên đường có đèn thì đêm ổn (`world_13`), còn lại gần như đen kịt: mặt đất đen hẳn, nhà chỉ còn bóng tím (`world_06`, `world_24`, `story_07`). Việc cần làm trước: nâng ánh sáng nền ban đêm, thêm một nguồn sáng nhẹ quanh nhân vật, thêm đèn ở quảng trường và chỗ làm nhiệm vụ. Lấy cảnh hoàng hôn làm chuẩn, vì đó là lúc game đúng chất Vice City nhất (`world_05`).
3. **Gom các lỗi hình ảnh thành một đợt sửa** (tác động 4, công sức S, thêm vào Gói 0):
   - một vệt xám nâu lơ lửng trên trời buổi sáng (`world_01`, `world_19`); nhiều khả năng là đèn phụ của `LookPresets` bị vẽ thành một mặt trời thứ hai;
   - xuống xe rồi vẫn còn hình người ngồi trên xe (`people_08`, `people_09`);
   - nước bắn ở màn ngập Ngày 0 và màn cano Ngày 6 hiện thành ô vuông trắng (`story_02`, `story_18`);
   - chữ trên tường phòng bình Ngày 7 bị ngược (`story_22`); chữ trên thảm Màn 4 lộn ngược so với camera;
   - tên tòa nhà (chữ cao khoảng 2,4 m) hiện xuyên vào cảnh phim và là dòng chữ to nhất màn hình trong campus (`cine_05`, `ui_17`);
   - gạch sân campus bị kéo giãn; chớp trắng lúc trúng đòn che mất nhân vật vài khung hình (`cine_10`, `cine_13`).

### Những điều khác ảnh cho thấy

- **Ban ngày trông như game di động sạch sẽ:** ánh sáng phẳng, màu trắng bị cháy, da sáng trông như thạch cao (`world_01`). Cần ánh sáng ngày có khối hơn (tác động 4, công sức S).
- **Bãi cỏ vằn chiếm nửa khung hình** ở hầu hết ảnh, chạy tới tận cửa cuốn nhà phố; phố không có vỉa hè lát, cửa cuốn nào cũng đóng (`world_10`, `world_35`). Thay cỏ và lát dải ven đường lên hạng 3 của đồ họa.
- **Mặt kính các tòa tháp là "giấy kẻ ô"**, nhìn xa thành vân nhiễu; BE6 không có cửa hay tầng trệt.
- **Căn tin ngoài thế giới mở có sàn cỏ và trống** (`world_28`), nên trận đánh căn tin Ngày 4 diễn ra trên bãi cỏ với bốn cái bàn.
- **Nhân vật đứng cứng, vải loang lổ khi nhìn gần**; xe máy thì đẹp (`people_08`, `people_11`).
- **HUD lúc đi tự do hợp phong cách Vice City** (`ui_11`, `world_13`). Reviewer giao diện rút lại đề xuất đổi nền menu.

### Rút lại hoặc hạ mức

- **Chỉnh sương ban ngày** không còn là ưu tiên: sương vẫn có tác dụng ở tầm xa (`world_32`). Vấn đề thật là đất trống.
- **"Tấm kính nghiêng" ở Vincom** nhiều khả năng do chỗ đặt máy ảnh của công cụ chụp (nằm trong lòng tòa nhà rỗng), không phải lỗi game. Nên đi bộ tới xem một lần cho chắc.
- **Số FPS trong ảnh** (31-60) không dùng để đánh giá được, vì lúc chụp có nhiều agent khác đang chạy.

### Thứ tự nên làm, sau khi đã xem ảnh

| # | Việc | Tác động | Công sức | Gói |
|---|---|---|---|---|
| 1 | Sửa HUD đè nhau trong nhiệm vụ và ở góc trên phải | 5 | S | 0 |
| 2 | Nâng ban đêm lên mức nhìn thấy được | 5 | S | 5 |
| 3 | Chỉ đường tới cột hồng khi đi tự do | 5 | S | 1 |
| 4 | Gọi xe ôm, xe buýt để bỏ qua chặng đã đi | 5 | S | 1 |
| 5 | Đợt sửa lỗi hình ảnh (vệt trên trời, người trên xe đỗ, ô vuông trắng, chữ ngược, tên tòa nhà) | 4 | S | 0 |
| 6 | Sửa phím trong trận đánh và tín hiệu phản đòn | 4 | S | 0 |
| 7 | Tạm dừng, thoát, lưu an toàn; thẻ hạng và thẻ thua | 4 | S | 0 |
| 8 | Cài đặt PC và giới hạn 60 khung hình | 4 | S | 2 |

Các việc còn lại giữ thứ tự như bảng ở mục 2.

## 4. Chi tiết theo từng mảng

Mỗi phát hiện có tác động từ 3 trở lên được ghi thành một khối năm dòng. Các mục nhỏ hơn gộp vào danh sách cuối mỗi mảng. Số thứ tự là số của chính reviewer, để tra lại bản gốc.

### 4.1 Đồ họa (`graphics.md`)

Reviewer tách hai thứ: "code làm X" (đã kiểm, có `path:line`) và "có lẽ trông như Y" (suy ra, mắt bạn quyết). Một con số định hướng cả bảng xếp hạng: 50 trên 84 cảnh truyện diễn ra ban đêm, 18 buổi sáng, 12 lúc rạng đông (giá trị `"tod"` trong `scripts/story/StoryMissions.gd`).

Lịch sử cần nhớ: ngày 2026-10-23 bạn bỏ VC-3 (neon và đèn cửa sổ), VC-6 (sơn xe, bảng màu trang phục) và VC-7 (vệt sáng) để tiết kiệm quota (`docs/superpowers/plans/2026-10-22-vice-city-art-direction.md:100-102, 143-145, 150-152`). Phát hiện 1 và 9 mở lại một phần VC-3 và VC-6; VC-7 không được đề xuất lại.

#### Đồ họa 1. Đêm không có neon, cửa sổ nào cũng sáng như nhau

- **Hiện tại:** `ViceStyle` có sẵn lớp neon ban đêm cho nhóm `vice_neon` (`scripts/ViceStyle.gd:38, 271-275`) nhưng không node nào vào nhóm đó. Ánh cửa sổ là một texture phát sáng cho mỗi kiểu mặt tiền, mức 0,12, cả ô sáng hoặc cả ô tắt (`ViceStyle.gd:91, 338-376, 587-598`); phép thử điểm ảnh ở `ViceStyle.gd:369` bắt nhầm cả dải biển "BÁNH MÌ" thành cửa sổ. Biển sáng duy nhất khi đi tự do là bảng ở cột trạm xe buýt (`scripts/roam/NightRoads.gd:415-426`). Kế hoạch chất lượng tả `night_city` có biển neon và mặt đường ướt (`docs/superpowers/specs/2026-10-29-quality-overhaul-and-phase-d-plan.md:156`); đèn đường và sương đã làm, neon và đường ướt thì chưa. Có lẽ trông như một thành phố tím sẫm, đèn đường đẹp, nhà cao tầng mờ đều, mặt tiền tối.
- **Vì sao đáng sửa:** phần lớn truyện là ban đêm. Vật liệu tự phát sáng gần như không tốn gì khi vẽ, và hiệu ứng tỏa sáng đã bật sẵn.
- **Đề xuất:** (1) `generate_city_textures.py` đã biết dải biển nằm đâu (`make_shophouse`, dòng 282): cho nó xuất thêm một bản đồ phát sáng, biển sáng hết cỡ theo màu riêng, cửa sổ 30-45 %; đặt mức sáng của nhà phố và mall khoảng 1,6, trên ngưỡng tỏa sáng ban đêm 1,4 (`scripts/LookPresets.gd:33`). (2) Cửa sổ lẫn lộn không cần shader: dùng phát sáng trên bộ tọa độ texture thứ hai (`emission_on_uv2`), ghi thêm trong `MapBuilder._emit_walls` (`scripts/MapBuilder.gd:1886`); lưới 8 x 8, khoảng 35 % ô sáng, ba màu (ấm, trắng lạnh, xanh tivi). (3) Đèn đỏ nóc nhà: một MultiMesh (vẽ nhiều bản sao trong một lần vẽ) cho 53 tòa từ 10 tầng (`MapBuilder.gd:1863-1866`).
- **Game tham khảo:** GTA III và Vice City đổi vật thể cửa sổ sáng và neon theo giờ ("time objects"), nên nhà cao tầng lấp lánh mà không tốn ánh sáng thật. Kamurocho của Yakuza dày đặc nhờ các hộp biển phát sáng xếp chồng.
- **Tác động / Công sức:** 5 / S đến M. Rủi ro: tỏa sáng quá tay; đổi UV2 động tới `tests/test_mapbuilder.gd`. Độ chắc: cao về code, trung bình về kết quả nhìn (reviewer không thấy được mức 0,12 hiện nay sáng cỡ nào).

#### Đồ họa 2. 2.578 nhà phố dùng chung ba mặt tiền

- **Hiện tại:** `mapdata.json` có 2.691 tòa nhà, 2.578 (96 %) kiểu `shophouse`. Tất cả dùng `assets/textures/city_shophouse_facade.png` (512 x 307 px cho 12 m), chứa ba căn "TRÀ SỮA", "TẠP HÓA", "BÁNH MÌ", căn nào cũng kéo cửa cuốn. Generator liệt kê 8 chữ biển nhưng chỉ 3 chữ vừa (`generate_city_textures.py:54, 294`). Mỗi nhà chỉ khác ở chỗ bắt đầu từ căn nào (`MapBuilder.gd:1094-1098`); cạnh nào của nhà cũng dán mặt tiền, kể cả hông và lưng (`MapBuilder.gd:1848-1853, 1872-1880`); ô texture không khớp chiều dài tường nên biển bị cắt giữa chừng (`MapBuilder.gd:1886-1908`). Mái nào cũng phẳng xám, 40 % có bồn nước (`MapBuilder.gd:115, 460`).
- **Vì sao đáng sửa:** đây là bề mặt người chơi chạy ngang suốt 5,5 km. Cửa cuốn đóng cả trưa lẫn tối làm thành phố như đang nghỉ bán.
- **Đề xuất:** (1) một atlas (một ảnh chứa nhiều ô) 2048 x 1024: hàng trên 8 mặt tiền khoảng 64 px/m, vẽ lúc đang mở cửa; hàng dưới là tường hông và tường sau có vết ố, cục nóng, chữ "KHOAN CẮT BÊ TÔNG" với số bịa. (2) Phân biệt mặt tiền và hông bằng cách thử có lòng đường trong khoảng 14 m theo hướng ra ngoài không (`MapBuilder._near_carriageway`, dòng 2190). (3) Số căn nguyên: `n = max(1, round(chiều dài / 4 m))`. (4) Nhuộm màu pastel theo mã nhà bằng màu đỉnh: 8 mặt tiền nhân 6 màu ra 48 dáng từ một vật liệu. (5) Ban đêm đổi sang bản cửa cuốn đóng.
- **Game tham khảo:** Ocean Drive trong Vice City trông đa dạng với vài bộ mặt tiền vì mỗi khách sạn đổi màu và biển chứ không đổi hình. Yakuza dùng lại vài vỏ nhà và dồn sự đa dạng vào tầm mắt.
- **Tác động / Công sức:** 5 / M. Rủi ro: quy ước UV mặt tiền có test, phải sửa theo. Độ chắc: cao về code và về chuyện lặp; trung bình về cảm giác "đóng cửa".

#### Đồ họa 3. Giữa lề đường và nhà không có lớp đường phố

- **Hiện tại:** ngoài campus, một con phố gồm nhựa, vạch kẻ, bó vỉa, cọ, cột đèn và nhà. Đất giữa bó vỉa và tường là cỏ (`MapBuilder.gd:431-433, 490-498`; `scripts/FreeRoam.gd:261-264`); vỉa hè chỉ có ở nơi OpenStreetMap có đường đi bộ (`MapBuilder.gd:626-631`). 88 tên địa điểm là một cọc mảnh với chữ nổi (`MapBuilder.gd:708-739`). Không tìm thấy xe đỗ, hàng rong, dây điện, mái hiên, thùng rác, ghế đá, băng rôn. Đồ có sẵn mà chưa dùng: `awning_blue.png`, `awning_red.png`, `wire_pole.png`, năm biển hiệu như `shop_bunbo.png`, `shop_suaxe.png`; ghế, bàn, dù trong `scripts/PropBuilder.gd:828, 853, 867`; hàng xe máy MultiMesh ở `scripts/FPTUCampusBuilder.gd:490`.
- **Vì sao đáng sửa:** thành phố sống nhờ đồ lặt vặt ngang tầm mắt. Lớp này cũng là chỗ để sau này đặt "trò nghịch" (thứ để đá đổ).
- **Đề xuất:** ba bước độc lập. 3a (S): dải lát 3 m ngoài mọi lòng đường có bó vỉa, làm như bó vỉa (`MapBuilder._emit_kerbs`, dòng 1694), phẳng ở y = 0,005 nên không đổi va chạm. 3b (M): mọi thứ trên 2,6 m để không cản người và camera: biển hộp dọc, mái hiên, cột điện với bó dây võng, cục nóng, băng rôn; gộp một lưới cho mỗi ô 128 m, tầm nhìn khoảng 300 m; chữ biển lấy từ 88 địa điểm trước. 3c (M): nơi trống ít nhất 2,5 m thì đặt hàng xe đỗ, bộ bàn ghế nhựa, xe nước mía hoặc bánh mì, chậu cây; vài người ngồi sẵn (`scripts/roam/CrowdImpostors.gd:56-69`).
- **Game tham khảo:** Yakuza làm bản đồ nhỏ thành dày bằng biển, xe đạp, thùng, máy bán hàng. "Quán Phở Anh Hai": ghế nhựa, bàn thấp, xe đỗ mang bản sắc Việt nhiều hơn kiến trúc. Vice City: vỉa hè, mái hiên, hàng cọ cho mỗi con phố một tiền cảnh.
- **Tác động / Công sức:** 5 / S (3a), M (3b), M (3c). Rủi ro: cảnh phim đứng trên điểm đã nướng và test của chúng đếm đồ vật, nên đồ mới phải theo luật `cine_clear_points()` như đèn (`NightRoads.gd:8-9, 52, 116-124`); có phố chỉ còn khoảng 1 m trống (`MapBuilder.gd:109`). Độ chắc: cao về cái có và không có; trung bình về chỗ trống ở phố dày.

#### Đồ họa 4. Sương ban ngày không che được gì, chân trời là bãi cỏ trống

- **Hiện tại:** sương ngày chạy từ 140 m tới 1.800 m, độ cong 1,4 (`ViceStyle.gd:76, 417-426`; `LookPresets.gd:69-73`). Theo phép tính của reviewer: dưới 1 % ở 200 m, khoảng 9 % ở 450 m, 22 % ở 700 m. Các khối nhà ngừng vẽ ở 700 m (Vinhomes, campus) và 450 m (dọc hành lang) (`MapBuilder.gd:105-108, 939-941`). Ngoài ba vùng dựng sẵn chỉ có một mặt cỏ 12 km (`FreeRoam.gd:251-270`). Có lẽ ban ngày nhà tan biến ở 410-450 m khi gần như chưa có sương.
- **Vì sao đáng sửa:** sương là thứ rẻ nhất để biến bản đồ nhỏ thành một thành phố lớn mờ xa.
- **Đề xuất:** thử bắt đầu 60 m, kết thúc 1.100 m, tối đa 0,9, cong 1,2 cho `day`, `dawn`, `campus_day`, để khoảng cách ngừng vẽ nằm trong sương. Thêm một vành trụ bán kính khoảng 2.500 m đi theo camera, vẽ bóng nhà cao tầng, ban đêm có chấm sáng thưa; một lần vẽ.
- **Game tham khảo:** bảng sương theo giờ của Vice City là lý do hòn đảo nhỏ có cảm giác lớn. Bản Definitive Edition bỏ sương, cả bản đồ lộ hết và trông như đồ chơi.
- **Tác động / Công sức:** 4 / S. Rủi ro: sương dày làm bệt màu pastel, nên đưa hai mức vào phím thử. Độ chắc: trung bình (phần trăm tính theo công thức sương của Godot, chưa ai nhìn).

#### Đồ họa 5. Bầu trời chỉ là dải chuyển hai màu

- **Hiện tại:** `ViceStyle._build_environment` tạo `ProceduralSkyMaterial` có màu đỉnh, màu chân trời và quầng mặt trời (`ViceStyle.gd:392-406`). Không có mây, sao, trăng. Bảng màu theo giờ thì chọn tốt (`ViceStyle.gd:67-98`).
- **Vì sao đáng sửa:** trong game tô phẳng, trời là bề mặt lớn nhất trên màn hình, nhất là khi ngồi xe.
- **Đề xuất:** một sky shader nhỏ giữ hai màu của look, thêm dải thứ ba ở chân trời, mặt trời to có quầng lúc rạng đông và hoàng hôn, trăng và sao ban đêm; không dùng `TIME` để khỏi dựng lại mỗi khung hình. Mây là một vòm lưới riêng đi theo camera, texture vệt mây vẽ bằng code, nhuộm theo look.
- **Game tham khảo:** Vice City (trời chuyển màu, quầng mặt trời quá cỡ, dải mây thấp); Sable và A Short Hike (trời phẳng nhiều dải với vài khối mây lớn).
- **Tác động / Công sức:** 4 / S đến M. Rủi ro: phải thử với mọi look, kể cả trong nhà. Độ chắc: cao về code, trung bình về mức hiệu quả.

#### Đồ họa 6. Đám đông là 24 người sạch sẽ lặp lại

- **Hiện tại:** người đi đường lấy từ 24 danh tính cố định, 8 mỗi khu, chỉ ba kiểu: sinh viên, thường dân, giảng viên (`CrowdImpostors.gd:11-18, 45-51`). Tối đa 60 người sống cộng 150 hình xa ở campus (`scripts/roam/PedestrianSpawner.gd:34-35`), nên mỗi dáng xuất hiện khoảng 26 lần. Thân là bảy mẫu Quaternius, quần áo một màu phẳng (`scripts/CharacterBuilder.gd:76-77, 1822-1843`); sinh viên đều mặc áo cam FPT (`CharacterBuilder.gd:1448-1452, 1529`). Mặt gọn gàng. Dàn nhân vật truyện thì nổi bật hơn nhiều (`scripts/story/StoryCast.gd:28-39`). Không ai có bóng tròn dưới chân; hình xa và đèn đường không đổ bóng (`CrowdImpostors.gd:92`, `NightRoads.gd:312`).
- **Vì sao đáng sửa:** bạn đã hai lần nói con người là quan trọng nhất, và từng muốn nhân vật "bẩn bựa lập dị". Đám đông là thứ trên màn hình giữa các nhiệm vụ.
- **Đề xuất:** (1) kiểu người đường phố, 16 mỗi khu: "ninja" chống nắng, cô mặc đồ bộ đội nón lá, shipper, người bán vé số, công nhân, học sinh, chú bụng bia; ưu tiên dáng (mũ, khẩu trang, bụng, túi). (2) Nón lá, mũ tai bèo, khẩu trang gắn vào chỗ đội mũ có sẵn (`scripts/characters/PS2Head.gd`). (3) Mặt "bẩn" trong `generate_character_textures.py`: quầng mắt, mũi cháy nắng, nốt ruồi, mồ hôi, răng vàng hoặc sún. (4) Bóng tròn tối dưới mọi người và xe. (5) Thêm thân từ gói Quaternius "Ultimate Modular Men" và "Women" (CC0), cần bạn cho phép tải.
- **Game tham khảo:** Vice City chia nhóm người đi đường theo khu. "Quán Phở Anh Hai": trang phục Việt thường ngày và mặt cường điệu trên thân đơn giản. Lego City: nhận ra nhân vật từ xa nhờ mũ và phụ kiện.
- **Tác động / Công sức:** 4 / M. Rủi ro: mỗi kiểu thêm một lưới nướng lúc tải, cần kiểm thời gian tải. Độ chắc: cao về con số, trung bình về mức "nhạt".

#### Đồ họa 7. Đi tự do không có thời tiết

- **Hiện tại:** mưa chỉ có ở bốn cảnh dựng sẵn: cơn mưa Màn 1 với 520 hạt (`scripts/RoadEvents.gd:61-79, 572-594`), vòi phun Ngày 5 (`scripts/combat/swords/SwordDuel.gd:36-37, 563-575`), sân thượng Ngày 7 (`LookPresets.gd:107-111`), một hiệu ứng trong `scripts/fx/FxPool.gd:33`. Đi tự do có năm buổi khô ráo (`FreeRoam.gd:81`). Kiểu Vice ép mọi vật liệu lì (`ViceStyle.gd:545-551`) và tắt phản chiếu (`ViceStyle.gd:415`), nên hiện không mặt đường nào trông ướt được.
- **Vì sao đáng sửa:** đêm neon ướt mưa là hình ảnh mạnh nhất hướng mỹ thuật này làm ra được, và mưa Sài Gòn đã là một miếng hài trong truyện (đường ngập Ngày 0).
- **Đề xuất:** thêm một trạng thái "Đêm mưa" cho vài đêm truyện và cho vòng phím [T]: nhựa đường bóng hơn (lưu và trả lại như `NightRoads._shared_materials`, `NightRoads.gd:405-426`); vệt phản chiếu kéo dài dưới mỗi đèn và biển sáng; vài vũng nước theo công thức của `SwordDuel`; mưa thưa, mờ, bám theo camera; look `rain_night` kéo sương về khoảng 300 m.
- **Game tham khảo:** GTA III và Vice City vẽ vệt phản chiếu kéo dài của quầng đèn trên đường ướt. Sleeping Dogs: nhựa ướt cộng neon. Mưa của Definitive Edition là vệt trắng dày che cả game, nên giữ mưa thưa.
- **Tác động / Công sức:** 4 / M. Rủi ro: phá luật "lì" cho một vật liệu, phải test đường về lại khô. Độ chắc: trung bình.

#### Đồ họa 8. BE6, nhà của bạn và điểm đầu mỗi ngày, là một khối hộp trơn

- **Hiện tại:** BE6 là một tòa nhà bản đồ bình thường: mặt bằng đùn lên, dán ô `tower`, mái phẳng (`MapBuilder.gd:300-352, 1863-1866`). "Giường" và "cửa" là hai điểm neo cạnh tường (`scripts/story/StoryRoam.gd:9-10, 173-177`). Cọ bị cấm trong vòng 25 m (`MapBuilder.gd:137`) nên quảng trường trống. Campus FPT thì có riêng 2.000 dòng dựng chi tiết (`scripts/FPTUCampusBuilder.gd`).
- **Vì sao đáng sửa:** bạn sống ở đó và muốn khu này lớn, nhiều trò nghịch. Ngày nào trong truyện cũng bắt đầu và kết thúc ở bức tường này.
- **Đề xuất:** một `BE6Builder` nhỏ theo kiểu campus: khối đế hai tầng có cửa hàng, sảnh có mái che và mặt kính sáng, bảng "BE6", chốt bảo vệ có thanh chắn, bồn cây, ghế, góc sân chơi, hai hàng xe đỗ, vương miện đèn trên nóc.
- **Game tham khảo:** GTA cho mỗi nhà an toàn một mặt tiền riêng để "nhà" là một nơi chốn. Yakuza làm vậy với vài tòa mốc giữa biển nhà chung chung.
- **Tác động / Công sức:** 4 / M. **Rủi ro cao với cảnh phim:** nhiều cảnh dàn ở BE6 (`cine_d0_wake`, `cine_day_start`, `cine_d7_intro`...) trên điểm đã nướng (`scripts/cine/CineStageBake.gd`); thêm hình khối ở đó phải nướng lại và chạy lại test. Độ chắc: cao về code, trung bình về công sức.

#### Đồ họa 9. Ba mẫu xe, ô tô ghép từ khoảng 20 khối hộp

- **Hiện tại:** giao thông gồm 20 xe tay ga, 3 ô tô, 2 xe buýt (`scripts/roam/RoamTraffic.gd:22`); một dáng tay ga nhiều màu sơn, một ô tô ghép từ khoảng 20 hộp (`scripts/PropBuilder.gd:425-453`; `RoamTraffic.gd:224-237`).
- **Vì sao đáng sửa:** ô tô có lẽ là vật vuông vức nhất trên đường; mọi xe máy chung một đường viền.
- **Đề xuất:** (1) khoảng một phần ba xe máy chở thêm: thùng shipper, chồng két, bình nước, chậu cây, tấm kính, người ngồi sau, gia đình ba người. (2) Thêm dáng xe số. (3) Ô tô: hai ba dáng dựng bằng code (taxi, xe 16 chỗ, ba gác), hoặc Kenney "Car Kit" (CC0, cần bạn cho phép tải). Phần màu sơn mở lại VC-6.
- **Game tham khảo:** các lớp xe của Vice City nhận ra được chỉ qua đường viền. Lego City: ít xe, mỗi xe một nét nhận diện ồn ào.
- **Tác động / Công sức:** 3 / M. Rủi ro: hộp va chạm của xe theo từng loại (`RoamTraffic.gd:23`), đồ chở thêm chỉ nên là hình. Độ chắc: cao về số lượng, trung bình về cảm nhận.

#### Đồ họa 10. Độ nét texture chênh 7 lần, hai phong cách vẽ trộn nhau

- **Hiện tại:** số điểm ảnh mỗi mét: mặt tiền nhà phố 43, mall 85, nhựa đường khoảng 123 (`FPTUCampusBuilder.gd:214`), cỏ khoảng 146, tòa tháp 171, gạch vỉa hè 320 (`MapBuilder.gd:459`). Mặt tiền là hình phẳng kiểu vector; texture mặt đất thì nhiễu hạt, làm cho kiểu cổ điển. Có lẽ bề mặt gần mắt nhất (mặt tiền) lại mờ nhất.
- **Vì sao đáng sửa:** game thời PS2 trông liền lạc phần lớn nhờ độ nét đồng đều.
- **Đề xuất:** chọn một đích khoảng 64 px/m; vẽ lại atlas nhà phố ở mức đó (phát hiện 2), nâng ô vỉa hè lên 4 m, thêm bản cỏ và vỉa hè kiểu Vice hai ba tông phẳng. Giữ hạt nhựa đường.
- **Game tham khảo:** Definitive Edition trộn texture nét với hình khối ít đa giác và trông tệ hơn.
- **Tác động / Công sức:** 3 / S đến M. Rủi ro thấp. Độ chắc: cao về con số, trung bình về mức lộ.

#### Đồ họa: các mục nhỏ (phát hiện 11, mỗi mục S)

- Tên tòa nhà và địa điểm là chữ nổi không chịu ánh sáng (`MapBuilder.gd:340-351, 720-733`), ban đêm có lẽ sáng trưng như chữ debug. Chuyển tên lên biển hộp của bước 3b.
- "Vệt sáng (trails)" trong cài đặt chỉ lưu một cờ (`scripts/GameFX.gd:233-237, 383-391`). Ẩn đi (đã có ở Gói 0).
- Khử răng cưa: đang dùng MSAA 2x cộng FXAA (`project.godot:41-42`); FXAA làm mềm chữ biển. Thử SMAA (có từ Godot 4.5).
- Thêm thanh "Độ phân giải 3D" 60-100 % (không có `scaling_3d` ở đâu cả); ở 60-70 % còn cho nét mềm kiểu PS2. A Short Hike có đúng cài đặt này.
- Nước kênh đứng yên (`MapBuilder.gd:453-456`): cho texture trôi chậm.
- Đổi buổi trong ngày cắt cứng trong một khung hình (`FreeRoam.gd:1105-1128`): chuyển mờ 1,5 giây.

**Công cụ chỉnh look không cần render.** Agent không được render, còn bạn chấm bằng cảm giác và ít thời gian. Reviewer đề xuất một phím debug khi đi tự do (ví dụ F10) đổi qua 2-3 bộ thông số cho look hiện tại và hiện tên bộ đó; bạn chạy một con phố, bấm vài lần rồi nói chọn bộ nào. Chỉ đụng `LookPresets.gd` và `FreeRoam._unhandled_input`. Dùng cho các phát hiện 1, 4, 5, 7.

### 4.2 Thế giới mở và vòng chơi (`openworld.md`)

Trả lời ngắn của reviewer: chưa có vòng chơi; 9 việc phụ nằm trong một khoảng 400 m giữa bản đồ, chỉ tồn tại trong một lượt truyện từ Ngày 1 và mất khi hết truyện; trong 500 m quanh BE6 không có trò nghịch nào; người đi đường chỉ phản ứng khi bị đụng; không có đồ sưu tầm, thống kê, đi nhanh; đi tự do trong truyện gần như luôn là ban đêm, lúc người và xe chỉ còn 30 %.

KHÁM PHÁ CAMPUS và giờ tự do trong truyện đang là hai nửa rời nhau: KHÁM PHÁ có điểm vào màn học và phím [T] chọn giờ nhưng không có việc phụ, điện thoại hay tủ đồ (`scripts/FreeRoam.gd:205-206`, `:220-223`); trong truyện thì ngược lại, và bản lưu đã có kết không chơi tiếp được (`scripts/MainMenu.gd:460`, `scripts/story/StoryDirector.gd:464`).

#### Thế giới mở 1. Kinh tế cụt: một nguồn kiếm, không chỗ tiêu, bộ đếm đứng yên bảy ngày

- **Hiện tại:** ví nằm trong `StageManager` và tự ghi "Nguồn kiếm duy nhất ở bản này" (`scripts/StageManager.gd:126-127`). `earn()` có một nơi gọi (`StageManager.gd:784`); `spend()` (`:294`) không có nơi gọi nào ngoài test. Việc phụ chỉ ghi kỷ lục, không trả tiền (`scripts/story/StorySideActivities.gd:278-293`); hạng nhiệm vụ truyện không trả gì. HUD vẫn hiện bộ đếm tám chữ số "00000000 CV" suốt (`scripts/ui/ViceHUD.gd:48`, `:177`; `FreeRoam.gd:1251-1261`). Phần thưởng bền duy nhất là màu mũ và áo khoác, nhìn từ sau lưng (`scripts/story/SideRewards.gd:18-31`).
- **Vì sao đáng sửa:** HUD kiểu Vice City hứa rằng tiền có ý nghĩa. Hiện không việc gì trong thế giới mở làm đổi một con số người chơi quan tâm.
- **Đề xuất:** vòng "Cóc Vàng" với ba nguồn và ba chỗ tiêu, đều trên hệ có sẵn. Nguồn (qua `StageManager.earn`): việc phụ theo hạng S 300 / A 200 / B 120 / C 60, gấp đôi lần đầu; thẻ hạng truyện S 400 / A 250 / B 150 / C 80; trò nghịch 50-150; thẻ thất lạc 25; thoát truy nã 40 mỗi sao. Chỗ tiêu: (1) tiệm sửa xe, ba nhánh ba cấp (300 / 700 / 1.500): "Pô độ", "Bình nitro", "Lốp bám", thêm đèn gầm và bộ còi; xe đã nhận bảng thông số (`PlayerBike.apply_speed_profile`, `scripts/PlayerBike.gd:733`) và nhiệm vụ truyện tự đổi sang thông số riêng nên an toàn (`scripts/combat/bike/BikeChase.gd:818-826`, `scripts/combat/bike/DriftDuel.gd:791-799`). (2) Quán ăn tại các địa điểm có sẵn trong dữ liệu bản đồ, tên hư cấu: trà sữa (60 giây chạy không tốn sức), bánh mì (đầy máu), cà phê sữa đá (nitro đầy nửa), 20-60 CV. (3) Năm sáu bộ đồ đi bộ 600 CV (áo mưa cánh dơi, đồ ngủ với dép tổ ong, áo chống nắng kiểu ninja, võ phục). Một lượt chơi kiếm khoảng 11.000-12.000, chỗ tiêu tổng khoảng 13.000. Lưu ở mục `[roam]` của `progress.cfg` (`StageManager.gd:267`, `:280`).
- **Game tham khảo:** tiệm độ xe của San Andreas; quán ăn của Yakuza (trả tiền để hồi máu, có danh sách món để hoàn thành); quần áo mua bằng tiền đua và việc vặt của Sleeping Dogs.
- **Tác động / Công sức:** 5 / M (trả thưởng S, quán S, tiệm xe M, đồ M). Rủi ro: xe nâng cấp làm lệch hạng đua phụ, cần xem Chế độ Dễ có thành quá dễ. Độ chắc: cao về khoảng trống, trung bình về công làm trang phục. **Bất đồng:** bản nhiệm vụ xếp "kinh tế tiền và cửa hàng cho truyện" vào nhóm không nên làm (hệ lớn phải cân cho một truyện 2 giờ); bản giao diện chỉ yêu cầu hoặc ẩn bộ đếm, hoặc cho nó tác dụng.

#### Thế giới mở 2. Việc phụ bị giấu, dồn một chỗ, khóa trong lượt truyện

- **Hiện tại:** `can_start` đòi truyện đang chạy từ Ngày 1 (`StorySideActivities.gd:114-129`); node chỉ do `StoryRoam` tạo (`scripts/story/StoryRoam.gd:140-142`). Cả chín điểm bắt đầu nằm giữa x 1.736 và 2.135, trong khi BE6 ở (3911, -409) và campus ở (0, 0): cách mỗi đầu khoảng 1,8 km. Chúng chỉ hiện trên radar trong 300 m (`StorySideActivities.gd:36`, `:133-149`), không có trên bản đồ [M] (`FreeRoam.gd:1186-1194`, `StoryRoam.gd:350-354`), không có trong điện thoại (`scripts/story/StoryPhone.gd:17`), không tin nhắn nào giới thiệu.
- **Vì sao đáng sửa:** đây là nội dung thế giới mở tốt nhất của game (đối thủ có tên, có bục, độ khó đã chỉnh) mà đa số người chơi sẽ không gặp, gặp rồi thì mất khi hết truyện.
- **Đề xuất:** (1) `FreeRoam` thêm `StorySideActivities` ở cả hai chế độ. (2) "CHƠI TIẾP SAU KẾT" cho bản lưu đã xong. (3) Hiện mọi điểm trên bản đồ [M] kèm chú giải; tab điện thoại "Việc phụ" ghi hạng tốt nhất và khoảng cách; một tin nhắn của Phúc tối Ngày 1 chỉ cuộc đua đầu. (4) Thêm 4-5 điểm ở hai đầu: giao trà sữa trong Vinhomes, võ đài ở sân cách BE6 266 m, giao hàng đi bộ trong sân trường, rồi một vòng đua quanh các tòa Beverly.
- **Game tham khảo:** Yakuza đưa mọi chuyện phụ và trò chơi nhỏ lên bản đồ và danh sách hoàn thành ngay khi mở. GTA cho đi tự do tiếp sau nhiệm vụ cuối.
- **Tác động / Công sức:** 5 / M (mục 1 và 3 là S, mục 2 S đến M, mục 4 M vì đường đua đo tay). Rủi ro: `StorySideActivities` gọi `story.busy`, `story.toast`, `story._music`, mỗi thứ cần phương án khi không có truyện. Độ chắc: cao.

#### Thế giới mở 3. BE6 chưa có trò nghịch

- **Hiện tại:** trong 500 m quanh BE6 chỉ có điểm vào Màn 1 ở KHÁM PHÁ (`FreeRoam.gd:747`), ba điểm neo truyện (`StoryRoam.gd:173-207`) và một bí mật ban đêm. Không có tương tác [E] nào ngoài các cột sáng (`FreeRoam.gd:2045-2050`; `StoryRoam.gd:1277`; `StorySideActivities.gd:367-378`), không có vật thể vật lý nào trong thế giới. Bộ hù dọa còn coi "gần sảnh BE6" là lúc yên tĩnh đáng dùng (`scripts/roam/RandomScares.gd:207`). Dữ liệu bản đồ quanh BE6 thì giàu mà chưa dùng: 12 hồ bơi, 21 sân, 23 công viên, kênh Hoa giấy cách 258 m, mall 385 m, 20 trạm xe buýt. Đề xuất 2026-10-21 có mục sân chơi BE6 (mục 10.4) nhưng chưa làm.
- **Vì sao đáng sửa:** bạn đã gọi tên điều này. Một danh sách mục tiêu ngớ ngẩn nhỏ là nội dung rẻ nhất tính theo tiếng cười, vì mỗi mục dùng lại một món đồ chơi đã chạy.
- **Đề xuất:** "Sổ tay nghịch ngợm", ba trang tám mục (BE6, đường phố, campus), là một tab điện thoại; mỗi dòng tích bằng tiếng đóng dấu và trả CV. Trang BE6, các mục không cần cơ chế mới: "Loa phường" (làm 8 người nhảy cùng lúc bằng loa kẹo kéo, `scripts/roam/Pedestrian.gd:449-460`), "Bấm còi nửa đêm" (`PlayerBike.horn_cheers`), "Siuuu trước sảnh" (`scripts/emotes/EmoteDirector.gd:152`), "Cơn lốc dép", "Cắt đuôi bảo vệ" (`WantedDirector.cleared`). Các mục cần thêm chút: "Tắm hồ bơi chung cư", "Bấm hết các tầng" (bảng 30 nút ở thang máy, bấm hết trong 6 giây), "Bấm chuông rồi chạy". Đồ chơi nhỏ, mỗi món dưới một ngày: chó shiba "Lu" đã có sẵn (`scripts/story/StoryShiba.gd:5-8`) đặt năm con để vuốt và cho ăn; đá cầu; "Trà sữa cho cả tầng" dùng thanh giữ khay của Màn 5; "Dắt xe" (chạy xe vào sảnh là bị bảo vệ nhắc). Trang campus: "Xin vía Cóc Vàng", "Tắm hồ sen", "Ngủ gật ở căn tin", "Thầy ơi em đây".
- **Game tham khảo:** Untitled Goose Game (danh sách trò chọc phá, mỗi trò một câu đố nhỏ với một món đồ); "gags" của The Simpsons: Hit & Run (khoảng 15 vật tương tác mỗi màn, mỗi vật một trò đùa, có trả xu); Bully (bom thối, bi, pháo và việc vặt gắn với từng chỗ trong trường).
- **Tác động / Công sức:** 5 / M cho sổ tay, trang BE6 và ba món đồ chơi (mỗi món thêm là S). Rủi ro: phình phạm vi, giữ trần 24 mục; mọi bộ dò chạy theo sự kiện hoặc 2-4 Hz. Độ chắc: cao về khoảng trống, trung bình về mức buồn cười cho tới khi chơi thử.

#### Thế giới mở 4. Thế giới chỉ phản ứng khi bị đánh

- **Hiện tại:** người đi đường có 12 câu, đều là khi va chạm (`Pedestrian.gd:61-65`), qua một bong bóng chung, nhiều nhất 4 giây một câu (`PedestrianSpawner.gd:54`, `:176-185`). Xe dừng chờ người chơi (`RoamTraffic.gd:49-53`) nhưng không bao giờ bấm còi. Tông người không bị phạt, theo thiết kế ("Không phạt gì", `Pedestrian.gd:5`). Mức truy nã chỉ tăng do vũ khí (`FreeRoam.gd:1403`). Người chơi bị truy nã mà ngồi xe thì không thể bị bắt (`scripts/wanted/WantedDirector.gd:580`), vũ khí cũng tắt khi lái (`FreeRoam.gd:1443`), nên trò truy nã chỉ có khi đi bộ. Thoát không được gì; bị bắt mất 120 giây nhặt rác (`scripts/wanted/CommunityService.gd:18-19`), luôn ở giữa Nguyễn Xiển dù bị bắt ở BE6 cách 1,9 km (`:27`, `:122`).
- **Vì sao đáng sửa:** phản ứng làm bản đồ nhỏ thấy sống, và là thứ rẻ nhất để thêm vì trạng thái, clip và bong bóng thoại đã có.
- **Đề xuất (mỗi dòng dưới một ngày):** (1) khoảng 40 câu bình luận theo khu và theo việc người chơi đang làm ("Vỉa hè của người đi bộ mà!", "Trễ điểm danh hả?"). (2) Mách lẻo: khi có sao, người gần đó chỉ tay "Bảo vệ ơi, nó kìa!". (3) Quay clip: 15 % người đứng xem quay lại, phút sau có tin nhắn "Clip bạn ném sầu riêng được 2,3k tim". (4) Xe chờ sau người chơi 1,5 giây thì bấm còi. (5) Tông ngã bằng xe cộng 1 điểm truy nã, ba lần trong 10 giây là một sao; xe cảnh sát bám trong 6 m suốt 3 giây thì "tuýt còi" bắt. (6) Phạt ở lề gần nhất, xen kẽ với gõ "bản kiểm điểm" (`scripts/TypingCore.gd`). (7) Thẻ "Cắt đuôi thành công", 40 CV mỗi sao.
- **Game tham khảo:** GTA V (người đứng xem quay phim và gọi cảnh sát); Bully (thước đo rắc rối, luật khác theo khu, phạt bằng trò chơi việc vặt); "diversions" của Saints Row 2.
- **Tác động / Công sức:** 4 / S đến M (mục 1-4 và 7 mỗi mục S; 5 và 6 cộng lại M). Rủi ro: mục 5 có thể gây bực trên đường BE6 tới FPTU, giữ điểm thấp. Độ chắc: cao về khoảng trống.

#### Thế giới mở 5. Khám phá không được gì: không đồ sưu tầm, thống kê, phần trăm hoàn thành, không cách bỏ qua 5,5 km

- **Hiện tại:** tìm trong `scripts/` các từ collectible, stunt, photo spot, fast travel, completion, "thành tựu", "sưu tầm" không ra gì trong code lối chơi. Bản đồ [M] có hai nhãn (`FreeRoam.gd:2184-2186`), không phóng, không điểm đến, không có 88 tên địa điểm. Tuyến BE6 tới FPTU dài 5.478 m và tối nào cũng phải chạy về giường BE6. Bảng tổng kết cuối chỉ liệt kê lựa chọn, bằng chứng, hạng (`scripts/story/StoryEndSummary.gd:5-7`).
- **Vì sao đáng sửa:** bản đồ thật và rộng; không có gì để tìm thì nó chỉ là quãng đường đi làm. Một con số hoàn thành là thứ khiến bạn mở lại game sau truyện.
- **Đề xuất:** (1) 30 "Thẻ sinh viên thất lạc" ở chỗ thật, mỗi thẻ một câu đùa vẽ bằng code ("Lò Văn Tèo · K17 · nợ môn 9 lần"), 25 CV, mỗi 10 thẻ mở một thưởng, đủ 30 được mũ vàng; có "máy dò" mua ở quán. (2) "Hồ sơ sinh viên": trang thống kê và phần trăm hoàn thành; phần lớn số liệu đã được lưu (`SideRecords`, `StoryChapters.best_ranks`, `StageManager.best_stats`). (3) Xe buýt giữa 33 trạm có sẵn, chỉ tới trạm đã đi qua, 10 CV. (4) Mười điểm chụp ảnh "Sống ảo" dùng cơ chế máy ảnh của màn rình (`scripts/story/missions/MissionStakeout.gd:5-11`). (5) Bản đồ có tên địa điểm, phóng bằng lăn chuột, bấm đặt điểm đến (`scripts/ui/ViceRadar.gd:58`).
- **Game tham khảo:** thẻ sưu tầm của Hit & Run; màn hình thống kê và danh sách 100 % của San Andreas; taxi của Yakuza (trả tiền, chỉ đi giữa các bến đã tìm ra).
- **Tác động / Công sức:** 4 / thẻ S đến M, trang thống kê S, xe buýt S, điểm chụp M, bản đồ M. Rủi ro: cần test rằng mọi thẻ nằm trên sàn tới được (`FreeRoam.free_spot_at`). Độ chắc: cao. Reviewer không đề xuất cầu nhảy vì xe bị ép xuống sàn mỗi khung hình (`PlayerBike.gd:250`, `:1360`).

#### Thế giới mở 6. Một emote trên cả vòng chọn, hộp đồ chơi không lớn thêm

- **Hiện tại:** vòng emote là một menu tròn đầy đủ với đúng một mục (`EmoteDirector.gd:23`). Tám vũ khí có sẵn với đạn vô hạn từ giây đầu (`scripts/weapons/WeaponData.gd:44-46`).
- **Vì sao đáng sửa:** game nghịch ngợm giữ nhịp bằng đồ chơi mới; emote gần như miễn phí vì clip đã có.
- **Đề xuất:** sáu emote từ clip có sẵn, mỗi cái có tác dụng lên thế giới ("Cúi chào", "Bó tay", "Nằm ăn vạ", "Tấn Vovinam", "Vẫy gọi", "Ngủ gật"); hai món chọc phá ("Vỏ chuối", "Pháo giấy"). Không khóa tám vũ khí đang có.
- **Game tham khảo:** kho đồ chọc phá của Bully, kiếm hoặc mua dần qua game.
- **Tác động / Công sức:** 3 / S. Rủi ro: vỏ chuối cần phép thử rẻ (tối đa ba vỏ, 10 Hz). Độ chắc: cao với emote, trung bình với vỏ chuối trên xe.

#### Thế giới mở 7. Giờ tự do trong truyện gần như luôn là đêm; màn học bị cắt khỏi truyện

- **Hiện tại:** giờ trong ngày do cảnh truyện hiện tại quyết định (`StoryDirector.gd:187-188`, `StoryRoam.gd:543`). Ở Ngày 1, 2, 3, 5, 6 cảnh buổi sáng nối ngay sang một cảnh ban đêm (`scripts/story/StoryMissions.gd:105-112`, `:139-144`, `:164-169`, `:213-220`, `:251-261`); chỉ Ngày 0, Ngày 4 và rạng đông Ngày 7 có đi tự do ban ngày. Ban đêm người và xe chạy ở 30 % (`PedestrianSpawner.gd:38`, `RoamTraffic.gd:24`). Điểm vào màn học không dựng trong truyện (`FreeRoam.gd:205-206`) dù Kết F cần hạng S ở ba màn học.
- **Vì sao đáng sửa:** bản ngày nắng, đông, pastel, tức đúng chất Vice City bạn chọn, gần như không được thấy trong truyện.
- **Đề xuất:** (1) một khung ban ngày tự do sau `dN_morning`, kết thúc ngay bằng giường hoặc nút "Chờ tới tối" trên điện thoại. (2) Lớp học cho phần thưởng: hạng A hoặc S đầu tiên ở một lớp cho một lợi thế nhỏ (Vovinam: +10 % sát thương cận chiến; căn tin: quán rẻ hơn 20 %...), mỗi ngày một lớp. (3) Nửa "phần thưởng" tự chạy được ở KHÁM PHÁ ngay hôm nay vì hạng đã lưu (`StageManager.best_stats`), là việc S, làm trước.
- **Game tham khảo:** Bully (lớp học là trò chơi nhỏ, qua là mở lợi thế dùng ngoài lớp); Persona 5 (mỗi ngày có khung tự do trước sự kiện chính buổi tối).
- **Tác động / Công sức:** 4 / M đến L. **Rủi ro cao nhất của bản này:** thêm cảnh vào chuỗi nên bản lưu cần mục chuyển đổi (`StoryMissions.MIGRATE`), CHỌN CẢNH cần cảnh mới. Độ chắc: trung bình; chưa kiểm được khung ban ngày có hợp với sự gấp gáp "còn N ngày" của truyện không.

#### Thế giới mở 8. Mọi cuộc gặp ngẫu nhiên đều là hù dọa

- **Hiện tại:** `RandomScares` hẹn một cảnh hù lớn mỗi 10-20 phút và một cảnh nhỏ mỗi 3-5 phút (`RandomScares.gd:31-32`, `:41-42`); `StoryNightEvents` thêm một cái mỗi 3-4 phút ban đêm (`scripts/story/StoryNightEvents.gd:22`). Ngoài ra không có gì xảy đến với người chơi trên đường.
- **Vì sao đáng sửa:** giọng của truyện là hài có vài đêm kinh dị; con đường giữa các nhiệm vụ thì chỉ có kinh dị.
- **Đề xuất:** một bộ hẹn `RoamEvents` dùng chung khoảng nghỉ với cảnh hù, chọn trong tám sự kiện 20-40 giây: shipper rơi hàng, sinh viên xin quá giang trước 07:30, Tí Nẹt Pô rồ ga thách đua tới ngã tư kế, gã phát tờ rơi "tool" để vả dép, chó của Chú Bảy chạy mất, đẩy giúp xe bánh mì. Bật "Giảm hù dọa" thì các sự kiện này có thể thay hẳn cảnh hù lớn.
- **Game tham khảo:** chuyện phụ của Yakuza bắt đầu khi đi ngang ai đó; sự kiện ngẫu nhiên của GTA V; "favours" của Sleeping Dogs.
- **Tác động / Công sức:** 3-4 / M (bộ hẹn S, mỗi sự kiện khoảng nửa ngày). Độ chắc: trung bình.

Thứ tự reviewer đề xuất: phát hiện 2 (mục 1 và 3) cùng phần trả thưởng của phát hiện 1; rồi chỗ tiêu và xe buýt; rồi sổ tay; rồi phản ứng, thẻ, trang hoàn thành; cuối cùng 6, 8, 7 (phần thưởng lớp học trước, khung ban ngày sau khi bạn đồng ý đổi nhịp).

### 4.3 Cảm giác điều khiển, camera, chiến đấu (`feel.md`)

Mọi con số dưới đây reviewer đọc từ code. Kết luận chung: lớp "đòn trúng" (đứng hình, rung, ba mức lực, cú quật, mũi tên mép màn hình, trợ đá) đang tốt. Độ cứng còn lại đến từ năm chỗ: phím bị rơi hoặc bắn nhầm trong trận; phòng thủ khắt khe và khó đọc; thân nhân vật khi chơi chỉ dùng 9 clip; xe có độ lái tính theo tốc độ tối đa; cận chiến lặp một vòng. `TPC` là `scripts/ThirdPersonController.gd`.

#### Điều khiển 1. Space, click và lăn né bắn nhầm trong trận đánh

- **Hiện tại:** một lần bấm Space được đưa cho `dive_filter`, rồi `jump_filter`; cả hai từ chối thì thành nhảy (`TPC:322-328`). `PlayerCombat.try_dodge` từ chối, tức người chơi nhảy cao 0,9 m giữa trận, khi: lăn né còn 0,15 giây hồi (`scripts/combat/PlayerCombat.gd:792`, `scripts/combat/CombatData.gd:39`); đang dính đòn hoặc đang lăn (`PlayerCombat.gd:794`), và lần bấm trong 0,12 giây cuối cú lăn thành một cú nhảy khi lăn xong (`TPC:63`, `:343`); đang cầm vũ khí khác tay không (`PlayerCombat.gd:396-404`). Trong đấu súng Space là nhảy, trừ khi đang giữ chuột phải thì là lao người tốn 50 trên 100 thanh tập trung (`scripts/combat/guns/BulletTime.gd:43`, `:202-206`). Lần bấm đánh chỉ được xếp hàng khi một đòn đang chạy (`PlayerCombat.gd:426-436`); trong lúc lăn (0,5 giây) và lúc dính đòn (0,35 giây) thì bị bỏ (`PlayerCombat.gd:383-389`). Dính đòn không hủy được bằng đỡ hay lăn, trúng đòn không cho bất tử ngắn (`PlayerCombat.gd:753-785`), mà trận nào cũng có 2 kẻ đánh cùng lúc (`scripts/story/missions/MissionFight.gd:70`).
- **Vì sao đáng sửa:** bấm Space để thoát mà lại nhảy rồi ăn đấm trên không; click trong lúc lăn thì không ra gì. Cả hai đọc thành "game lờ mình", gốc phổ biến nhất của "đánh không đã".
- **Đề xuất:** trong trận, `try_dodge` luôn nhận lần bấm (Space không bao giờ nhảy). Thêm bộ đệm phím 0,2 giây cho đòn nhẹ, đòn nặng và lăn. Cho lăn hủy trạng thái dính đòn sau 0,15 giây. Sau khi trúng một đòn, 0,3 giây không bị kẻ khác đánh trúng. Cho lăn khi cầm súng lục và shotgun.
- **Game tham khảo:** Batman Arkham và Sleeping Dogs (bấm trong lúc hồi được nhớ lại và ra ở khung hình rảnh đầu tiên); Max Payne 3 và GTA V (lăn chiến đấu khi cầm súng, tách khỏi cú lao bắn); Sifu (sau khi trúng đòn có một khoảng kẻ thứ hai không đánh trúng được).
- **Tác động / Công sức:** 4 / S. Rủi ro: bot (`tests/sim_story_brawls.gd`, `sim_gunfight`) được chỉnh khi chưa có các thứ này; lăn khi cầm súng làm đấu súng dễ hơn. Độ chắc: cao về đường code; chưa kiểm được người thật chạm các mép này thường xuyên cỡ nào.

#### Điều khiển 2. Phản đòn hẹp như Sifu, đòn nhẹ không có tín hiệu trên màn hình

- **Hiện tại:** đỡ hoàn hảo là bấm [Q] nhiều nhất 0,2 giây trước khi đòn trúng, và chỉ được tính khi [Q] đã nhả 0,35 giây (`CombatData.gd:31-32`, `PlayerCombat.gd:718`, `:1176-1184`); giữ đỡ sớm là mất phản đòn. Đòn nhẹ của địch báo trước bằng thế tay 0,20-0,27 giây rồi vung 0,18 giây (`CombatData.gd:67-69`, `:79`, `:84-104`). Tín hiệu chỉ là thế tay (`scripts/combat/MeleeEnemy.gd:575-576`); chớp đỏ và vòng nhấp nháy chỉ dành cho đòn nặng (`MeleeEnemy.gd:585-587`, `scripts/combat/CombatHUD.gd:326-330`). Lõi cận chiến không đọc độ khó. Trúng đòn nặng là nằm 1,5 giây cộng 0,9 giây đứng dậy (`TPC:71-72`, `PlayerCombat.gd:778-779`). Đỡ nằm ở [Q], cùng ngón với [A] (`PlayerCombat.gd:1177`).
- **Vì sao đáng sửa:** với phản xạ khoảng 0,25 giây, lần bấm phải rơi vào một lát 0,1-0,2 giây của một thế tay 0,4 giây, đọc trên một trong nhiều kẻ giống nhau ở cách 3,5-6,5 m. Đó là bài kiểm tra kỹ năng khó trong một game hài; đọc trượt thì nằm sàn tới 2,4 giây.
- **Đề xuất:** trong 0,3 giây cuối trước khi đòn nhẹ trúng, làm sáng kẻ tấn công (viền trắng vàng hoặc vòng vàng) và phát một tiếng tick lên giọng: đỏ vẫn là "lăn", vàng là "[Q] ngay". Cửa sổ 0,2 thành 0,3 (Thường) và 0,4 (Dễ) qua `Difficulty.pick`; thời gian phải nhả [Q] 0,35 thành 0,25. Lăn dậy: Space sau 0,5 giây nằm sàn. Thêm phím đỡ thứ hai (Mouse 4, hoặc [F] trong trận).
- **Game tham khảo:** Batman Arkham (biểu tượng phản đòn trên đầu kẻ tấn công suốt lúc lấy đà); Sleeping Dogs (kẻ tấn công sáng đỏ khoảng nửa giây); Sifu (cửa sổ hẹp cỡ này, nhưng đỡ thường cũng được thưởng).
- **Tác động / Công sức:** 4 / S. Rủi ro: trận đánh dễ hơn; nếu mô phỏng cho thấy vậy thì tăng độ dài chuỗi đòn hoặc số kẻ tấn công ở Thường. Độ chắc: cao về con số, trung bình về kết luận (chưa cảm được thế tay dễ đọc cỡ nào khi chuyển động).

#### Điều khiển 3. Đi ngang và đi bộ phát sai clip

- **Hiện tại:** phần thiết lập có nêu `Run_Left`, `Run_Right`, `Run_Back` (`scripts/CharacterBuilder.gd:2489`) nhưng di chuyển chỉ phát `Idle`, `Walk`, `Run` (`CharacterBuilder.gd:2584-2596`). Khi ngắm, thân quay theo camera và đi mọi hướng ở 2,2 m/s (`TPC:93`, `:672-674`); khi đỡ, thân quay về mục tiêu (`PlayerCombat.gd:1088-1092`); cả hai đều phát clip tiến trong khi thân trượt ngang hoặc lùi. `Walk` chỉ được chọn dưới khoảng 1,47 m/s (`CharacterBuilder.gd:2578`, `:2589`) trong khi đi [Ctrl] là 1,7 m/s (`TPC:43`), nên phát `Run` làm chậm.
- **Vì sao đáng sửa:** chân trượt đúng ở hai trạng thái camera gần thân nhất là thứ khiến nhân vật trông như con rối. Bạn từng chê nhân vật "như khối hình".
- **Đề xuất:** tham số `move_local` (góc giữa vận tốc và hướng thân): lệch trên 45 độ phát `Run_Left` hoặc `Run_Right`, trên 135 độ phát `Run_Back`. Nâng ngưỡng đi bộ lên khoảng 2,4 m/s.
- **Game tham khảo:** GTA V và Max Payne 3 đổi sang bộ đi ngang tám hướng khi ngắm.
- **Tác động / Công sức:** 3 / S. Rủi ro: cần kiểm ba clip có trong mọi file thân. Độ chắc: cao rằng clip chưa dùng; chưa kiểm clip trông thế nào.

#### Điều khiển 4. Thân nhân vật khi chơi dùng 9 clip; bộ chuyển động tác và 89 clip CC0 chỉ cảnh phim dùng

- **Hiện tại:** chiến đấu khi chơi phát các clip của file thân: `Punch_Right`, `Punch_Left`, `Kick_Right`, `Kick_Left`, `Sword_Slash`, `HitRecieve`, `HitRecieve_2`, `Roll`, `Death` (`CharacterBuilder.gd:87-89`); chuỗi của người chơi là đấm trái, đấm phải, rồi `Sword_Slash` đóng vai cùi chỏ (`CombatData.gd:19-23`); ngã là `Death`, đứng dậy là `Death` chạy ngược (`CharacterBuilder.gd:92-93`). Cảnh phim thì chọn động tác qua nhiều tầng với bộ chuyển động tác lúc chạy (`scripts/cine/CineMoves.gd:1-12`, `scripts/cine/CineRetarget.gd:1-18`); không gì trong `scripts/combat/`, `scripts/weapons/` hay `TPC` gọi `CineRetarget`. Hai file trong `assets/models/quaternius/anim_library/` có 46 và 43 clip, trong đó có `Pistol_Aim_Neutral`, `Pistol_Shoot`, `Pistol_Reload`, `Punch_Jab`, `Punch_Cross`, `Melee_Hook`, `Hit_Head`, `Hit_Chest`, `Hit_Knockback`, `LayToIdle`, `Sword_Regular_A/B/C`, `Sword_Block`, `ClimbUp_1m_RM`, `Slide_Start`. Súng khi đi bộ không có động tác thân: thay đạn là một tiếng và một bộ đếm (`scripts/weapons/WeaponDirector.gd:216-222`), không tìm thấy thế ngắm nào áp lên người chơi.
- **Vì sao đáng sửa:** trận đánh trong cảnh phim đẹp hơn trận người chơi điều khiển, với tài nguyên đã có sẵn. Thế ngắm, độ giật và thay đạn nhìn thấy được là phần lớn của "bắn ra bắn" ở góc nhìn thứ ba.
- **Đề xuất:** nướng sẵn, không lấy mẫu trực tiếp: lúc khởi động, chuyển một danh sách clip thư viện sang bộ xương nam và nữ một lần rồi thêm vào AnimationPlayer như clip thường (lưu đệm dưới `user://`). Đợt đầu theo thứ tự: súng (thế ngắm theo góc ngẩng, `Pistol_Shoot` mỗi phát, `Pistol_Reload` khớp 1,6 và 2,4 giây); cận chiến (jab, cross, hook; `Hit_Head`, `Hit_Chest`, `Hit_Knockback`; `LayToIdle`); gậy và katana.
- **Game tham khảo:** Sleeping Dogs và Yakuza: mỗi nút trong chuỗi có dáng riêng dễ đọc, mỗi phản ứng cho biết đòn nặng cỡ nào.
- **Tác động / Công sức:** 5 / M cho phần nướng và đợt súng, L cho cả ba đợt. Rủi ro: thời gian nướng lúc khởi động; ngưỡng 3 ms nếu lấy mẫu trực tiếp. Độ chắc: cao rằng clip và bộ chuyển có sẵn mà chưa dùng; trung bình về công sức; chưa kiểm chất lượng clip trên thân của game.

#### Điều khiển 5. Xe đi tự do quay vòng 15 m trong phố, và 126 độ mỗi giây ở tốc độ tối đa

- **Hiện tại:** tốc độ quay bằng `steer_input x steer_speed (2,2 rad/s) x clamp(speed / max_speed_ms, 0,25, 1,0)` (`scripts/PlayerBike.gd:103`, `:1313`, `:1326`), tức tính theo tốc độ tối đa của bảng thông số. Với bảng đi tự do (33,3 m/s, `PlayerBike.gd:44`): ở 40 km/h vòng quay 15 m, ở 120 km/h quay 126 độ mỗi giây. Một góc 90 độ dưới 30 km/h cần 2,9 giây bẻ hết lái. Cùng xe đó ở bảng màn cũ (22,5 m/s) quay vòng 10 m, nên việc nâng tốc độ tối đa cho đi tự do đã làm xe quay chậm hơn 48 % ở cùng tốc độ phố. Drift chỉ là nhân lái 1,5 lần, một góc xoay hình và khói (`:1321`, `:1331`).
- **Vì sao đáng sửa:** trong phố BE6 và bãi xe thì xe nặng và rộng; trên đường lớn một cú chạm phím lại quăng đầu xe. Ngược với điều người chơi mong đợi, và bạn ngồi xe này nhiều hơn làm bất cứ việc gì khác.
- **Đề xuất:** thêm `steer_curve` tùy chọn vào bảng thông số: tốc độ quay theo tốc độ tuyệt đối. Điểm gợi ý: 0 m/s 1,1; 6 m/s 1,5; 14 m/s 1,5; 22 m/s 1,35; 33 m/s 1,1 rad/s. Màn 1, Màn 2, rượt đuổi và các trận đấu giữ công thức cũ. Bước hai tùy chọn: khi drift cho hướng đi trễ sau đầu xe tới 15 độ để xe trượt thấy được.
- **Game tham khảo:** xe máy của San Andreas và GTA V: bẻ hết lái ở tốc độ thấp gần như quay tại chỗ, tốc độ càng cao lái càng nhẹ tay.
- **Tác động / Công sức:** 4 / S cho đường cong, M nếu kèm trượt drift. Rủi ro: đua phụ và giao hàng dùng bảng này, nhịp bot đã chỉnh theo nó (`scripts/story/SideRaceRivals.gd:103-105`). Độ chắc: cao về phép tính, trung bình về cảm giác (đầu vào lái được làm mượt, `PlayerBike.gd:1311`).

#### Điều khiển 6. Ngồi xe không nhìn quanh được

- **Hiện tại:** góc camera đuổi là góc xe cộng một độ lệch lò xo (`scripts/camera/BikeCamRig.gd:97`, `:124`). `PlayerBike.gd` và `BikeCamRig.gd` không đọc chuyển động chuột; không có phím nhìn sau.
- **Vì sao đáng sửa:** đi bộ thì chuột xoay góc nhìn, lên xe thì chuột không làm gì, trong một thế giới mở nơi người chơi đang tìm cột sáng, kẻ đuổi và ngõ rẽ.
- **Đề xuất:** chuột thêm độ lệch nhìn (xoay tới 150 độ mỗi bên, ngẩng -10 đến +25 độ); tự về giữa sau 1,5 giây; giữ [C] nhìn sau.
- **Game tham khảo:** GTA V (nhìn tự do có tự về giữa sau khoảng một giây, có nút nhìn sau).
- **Tác động / Công sức:** 3 / S đến M. Rủi ro: test khung hình camera xe giả định góc khóa. Độ chắc: cao rằng chưa có.

#### Điều khiển 7. Tốc độ và pha sát nút bị "bán rẻ" ngoài Màn 1

- **Hiện tại:** góc nhìn theo tốc độ đã mạnh (70 lên 86, +8 khi nitro; `scripts/camera/CameraRules.gd:70-73`), không cần đổi. `FxPool` có loại `speed_lines` (`scripts/fx/FxPool.gd:35`) nhưng ngoài test không ai gọi. Rung đường ở tốc độ tối đa là 8 mm (`CameraRules.gd:82`). Pha sát nút cho tiếng vút, rung nhẹ và +8 nitro (`PlayerBike.gd:1420-1432`), nhưng bảng hiện và bộ đếm chuỗi chỉ nối ở HUD Màn 1 (`scripts/HUDManager.gd:129-130`, `:356-371`).
- **Vì sao đáng sửa:** lạng lách giữa dòng xe ở 120 km/h là món đồ chơi hay nhất của xe, và khi đi tự do nó trả thưởng trong im lặng.
- **Đề xuất:** phát `speed_lines` trên 75 % tốc độ tối đa và khi nitro; rung đường 0,008 lên 0,02 m trên 90 km/h; "SÁT NÚT x3", bộ đếm chuỗi 6 giây và nhịp đập thanh nitro khi đi tự do và khi rượt đuổi; chuỗi 5 thì tặng 1 giây tăng tốc.
- **Game tham khảo:** Burnout (sát nút và chạy ngược chiều làm đầy thanh boost, có bộ đếm trên màn hình).
- **Tác động / Công sức:** 3 / S. Độ chắc: cao.

#### Điều khiển 8. Cận chiến có một vòng tối ưu và quá ít thứ khác nhau để đánh

- **Hiện tại:** chuỗi tốt nhất với một tên lính là jab, cross, cùi chỏ rồi [E] (`CombatData.gd:19-23`, `:89`). Hai động tác kết thúc luân phiên (`PlayerCombat.gd:829`). Bốn kiểu địch cộng trùm katana đều dựng từ cùng bộ đấm, đá, đỡ, né (`CombatData.gd:83-110`). Địch bị quật ngã thì bỏ qua mọi đòn trong 2,1 giây (`MeleeEnemy.gd:736`, `:860`). Không có bộ đếm chuỗi; hạng chấm theo thời gian, máu mất, số lần thử lại, số hạ gục (`scripts/story/StoryRank.gd:13-21`).
- **Vì sao đáng sửa:** đây là "nhạt, dễ, lặp" của bạn ở dạng cơ chế: trận thứ năm đòi đúng ba cú click của trận đầu.
- **Đề xuất:** bộ đếm chuỗi (ở x8, lần [E] kế là hạ gục tức thì); đòn kết thúc kẻ đang nằm ([E] trong 2,2 m); đòn kết thúc theo bối cảnh (tường trong 1,5 m, bàn, ô tô; nhóm cú quật đã có ở `scripts/combat/Impact.gd:206-220`); ba kiểu địch mới: cầm ghế hoặc mũ bảo hiểm (đòn nào cũng không đỡ được, rơi đồ khi choáng), đô con (đòn nhẹ không làm loạng choạng, biết ôm giữ), ném dép từ 6 m.
- **Game tham khảo:** Batman Arkham (bộ đếm combo mở đòn hạ đặc biệt, đòn hạ kẻ nằm, loại địch cấm một thói quen); Sleeping Dogs (đòn kết thúc tại vật được đánh dấu); Yakuza (heat action đổi theo vật cầm tay và chỗ đứng). Bản game tham khảo xếp "đòn kết thúc theo vật đường phố có đánh dấu một màu" ở hạng 4 và gợi ý 6-8 loại vật hài: thùng rác có bánh, xe bánh mì, chồng ghế nhựa, xe đỗ, tủ lạnh, giá khay căn tin.
- **Tác động / Công sức:** 4 / M (riêng bộ đếm và đòn kẻ nằm là S). Rủi ro: mỗi kiểu địch cần chạy mô phỏng ở cả hai độ khó. Độ chắc: cao về cái đang có, trung bình về cân bằng.

#### Điều khiển 9. Đòn chỉ với tới khoảng 3 m trong khi khóa mục tiêu tới 7 m

- **Hiện tại:** khóa mềm chọn mục tiêu tới 7 m (`CombatData.gd:40-41`, `PlayerCombat.gd:273-302`). Một đòn bước tới nhiều nhất 1,2 m (`CombatData.gd:17`, `PlayerCombat.gd:1043-1061`). Reviewer ước tính jab đứng yên trúng từ khoảng 2,9 m; địch đi vòng ở 2,7-3,4 m.
- **Vì sao đáng sửa:** chỉ hướng vào kẻ đã khóa cách 4-6 m rồi click thì vung vào không khí.
- **Đề xuất:** đòn đầu vào mục tiêu đã khóa ngoài tầm thì lướt tới 12 m/s trong tối đa 0,2 giây (trần 4 m); không lướt vào kẻ đang chớp đỏ.
- **Game tham khảo:** freeflow của Batman Arkham.
- **Tác động / Công sức:** 3 / S. Độ chắc: trung bình (con số 2,9 m là tính tay, không phải đo).

#### Điều khiển 10. Súng: độ nhạy khi ngắm, không có trúng đầu, tâm ngắm tĩnh, dịch chuyển tức thời vào chỗ nấp

- **Hiện tại:** độ nhạy chuột là một hằng số 0,0022 rad mỗi điểm ảnh ở cả góc nhìn 70 lẫn góc ngắm 50 (`TPC:83`, `:92`, `:777-778`). Mọi phát trúng tay súng là một lượng cố định theo vũ khí (`scripts/combat/guns/GunData.gd:28`, `:88`, `scripts/combat/guns/Gunman.gd:735-757`). Độ tản cố định, tâm ngắm có hai cỡ (`scripts/weapons/WeaponData.gd:14`, `WeaponDirector.gd:248`). Vào chỗ nấp là đặt vị trí trong một khung hình, xa tới 1,5 m (`scripts/combat/guns/PlayerCover.gd:117-131`).
- **Vì sao đáng sửa:** ngắm cho cảm giác nhanh hơn bắn từ hông; phát bắn cẩn thận vào mặt nạ được trả như phát vào đầu gối.
- **Đề xuất:** độ nhạy nhân theo mức phóng (0,67 khi ngắm hết); vùng đầu trên 1,45 m gây 2,4 lần, một viên súng lục là hạ, kèm chữ "TRÚNG ĐẦU" trên thẻ hạng; tâm ngắm nở +0,4 độ mỗi phát; trượt vào chỗ nấp trong 0,15 giây, [A] và [D] nhích sang ô kế.
- **Game tham khảo:** Max Payne 3 (trúng đầu kết thúc ngay); GTA V (độ nhạy ngắm theo mức phóng); Gears of War (trượt vào chỗ nấp).
- **Tác động / Công sức:** 3 / S. Rủi ro: trúng đầu rút ngắn đấu súng. Độ chắc: cao về cái thiếu; chưa kiểm 0,0022 có hợp chuột hay touchpad của bạn không.

#### Điều khiển 11. Đầu vào: không tay cầm, không đổi phím, không chỉnh độ nhạy

- **Hiện tại:** không có code tay cầm nào; `project.godot` không có mục `[input]`; 16 hành động đăng ký bằng code (`TPC:222-239`, `PlayerBike.gd:259-278`). Reviewer này đếm 37 lần hỏi phím thô, 43 phép so mã phím và 27 lần đọc nút chuột trong 36 file, so với 18 lần đọc hành động (bản giao diện đếm 302 chỗ trong 52 file; hai cách đếm khác nhau). File cài đặt không có độ nhạy hay đảo trục Y (`scripts/GameFX.gd:87-115`).
- **Vì sao đáng sửa:** một giá trị cố định không hợp cả chuột lẫn touchpad. Đổi phím: vừa phải. Tay cầm: thấp với bạn hôm nay, cao nếu có ngày game được chơi trên TV với bạn bè.
- **Đề xuất:** (1) ngay, S: thanh độ nhạy 0,4x-2,5x và đảo Y. (2) Bảng đầu vào, M: một file khai báo mọi hành động, thay dần các chỗ đọc thô. (3) Đổi phím, S sau bước 2. (4) Tay cầm, L sau bước 2 (vùng chết, trợ ngắm kiểu GTA V, nhãn phím đổi theo thiết bị, rung theo ba mức lực).
- **Game tham khảo:** trợ ngắm hút và hãm của GTA V.
- **Tác động / Công sức:** 3 cho bước 1, 2 cho phần còn lại / S, M, S, L. Độ chắc: cao.

#### Điều khiển 12. Đi bộ: không trèo được gì, chạy nước rút 6 giây, không trượt

- **Hiện tại:** người chơi bước lên 0,35 m và nhảy 0,9 m (`TPC:62`, `:78`, `:691-713`); không có trèo hay bám mép. Nước rút 6 giây rồi cần khoảng 3 giây mới chạy lại (`TPC:55-59`).
- **Vì sao đáng sửa:** bạn muốn BE6 đầy trò nghịch; nóc xe, bồn cây, sạp hàng, tường thấp là sân chơi, mà với cú nhảy 0,9 m thì phần lớn ngoài tầm.
- **Đề xuất:** trèo lên vật cao 0,5-2,0 m trong 0,45 giây (thư viện có `ClimbUp_1m_RM`); trượt bằng [Ctrl] khi đang chạy nước rút; nước rút 10 giây khi đi tự do. Ban đầu chỉ cho trèo khi đi tự do.
- **Game tham khảo:** GTA V (chạy cộng nhảy là tự vượt vật cao ngang ngực); Sleeping Dogs.
- **Tác động / Công sức:** 3 / M. Rủi ro: trèo vào hình khối nhiệm vụ vốn để chặn. Độ chắc: cao rằng chưa có; chưa kiểm bao nhiêu vật ở BE6 nằm trong tầm trèo.

#### Điều khiển 13. Tông xe chỉ là giảm tốc

- **Hiện tại:** tông xe khác nhân tốc độ với 0,35, phát tiếng va và rung (`PlayerBike.gd:1558-1585`); người lái không bao giờ rời yên khi đi tự do; xe không bốc đầu, không nhảy (`PlayerBike.gd:1344`).
- **Vì sao đáng sửa:** tông trực diện ở 100 km/h mà chỉ khựng nhẹ là kết cục kém hài nhất. Đồ nghề cho kết cục hay hơn đã có: cú lộn hài của dân đua (`scripts/combat/bike/BikeCombatData.gd:115-124`) và trạng thái SPLAT vô hại (`TPC:716-739`).
- **Đề xuất:** văng khỏi xe, chỉ khi đi tự do, trên 70 km/h, khi tông trực diện; không bao giờ trong nhiệm vụ tính giờ, không mất máu. Bốc đầu bằng Space khi không bẻ lái.
- **Game tham khảo:** San Andreas và GTA V (bay qua ghi đông là thất bại đặc trưng của xe máy).
- **Tác động / Công sức:** 3 / M. Độ chắc: cao về cái đang có, trung bình về tần suất kích hoạt.

### 4.4 Nhiệm vụ cốt truyện và nhịp (`missions.md`)

Kết luận của reviewer: bản thân các nhiệm vụ đang tốt. Phần yếu là mọi thứ quanh chúng: chặng đường giữa các nhiệm vụ, thẻ trước và sau, lúc người chơi bị kẹt, và việc không gì người chơi kiếm được hay chọn làm đổi thứ họ chơi tiếp theo.

Ngân sách thời gian của lần chơi đầu (ước tính từ mốc hạng, không phải đo): nhiệm vụ Ngày 1-7 cộng Ngày 0 và màn trốn đêm khoảng 40-85 phút; chạy xe tự do giữa BE6 và các cột sáng 5 x 5,5 km cộng 5 x 2,4 km = 39,5 km, khoảng 20-30 phút; cảnh phim, cuộc gọi, 31 thẻ hạng khoảng 16 phút. Ngày 0-2 nghiêng về xe: 7 trên 16 đoạn chơi là ngồi xe, và cùng một con đường 5,5 km xuất hiện ba lần trong 20 phút đầu. Đường cong cả tuần thì đúng (Ngày 1 dạy, Ngày 2 nhanh, Ngày 3 và 5 là hai ngày hành động dài, Ngày 4 xã hội cộng kinh dị, Ngày 6 xả hơi, Ngày 7 leo tháp).

#### Nhiệm vụ 1. Chặng đường chiếm khoảng một phần ba thời lượng mà không có gì xảy ra

- **Hiện tại:** ngày nào cũng kết ở giường BE6 (`scripts/story/StoryMissions.gd:92,132,157,183,207,245,278`) và đa số ngày bắt đầu ở xa (`:109`, `:167`, `:194`, `:259`). Không tìm thấy taxi, đi nhanh, xe ôm; chỉ có gợi ý "không gọi xe được" (`scripts/story/StoryRoam.gd:47`). Trong lúc chạy chỉ có một cảnh hù đêm mỗi 3-4 phút (`scripts/story/StoryNightEvents.gd:22`). Đi tự do không có đường GPS tới cột truyện: `RouteGuide` chỉ được dùng trong `BikeChase`, `DriftDuel`, `SideRace`, `SideDelivery`.
- **Vì sao đáng sửa:** mười chặng, 39,5 km, 20-30 phút giữ [W] trên hai con đường đã thuộc, với một chủ dự án ít thời gian và từng chê game "nhạt và lặp".
- **Đề xuất:** trong `StoryRoam`, khi cột hiện tại xa hơn khoảng 400 m, không bị truy nã, và đường đó đã chạy một lần trong bản lưu này, hiện "Giữ [T] gọi xe ôm tới cột hồng" ([T] chưa dùng trong truyện, `scripts/FreeRoam.gd:108`). Giữ 1 giây: mờ màn hình, thẻ 3 giây với một câu đùa của tài xế, đặt người chơi ở điểm trở về có sẵn (`StoryRoam._return_xf`, `:231`). Không tự động. Riêng ra, cho đi tự do vạch mũi tên tới cột truyện bằng `scripts/combat/bike/RouteGuide.gd`.
- **Game tham khảo:** taxi có "skip trip" của GTA IV và V; taxi của Yakuza và Sleeping Dogs.
- **Tác động / Công sức:** 5 / S. Rủi ro: ít dịp tình cờ gặp việc phụ. Độ chắc: cao về code, trung bình về số phút.

#### Nhiệm vụ 2. Thắng mà như bị chấm thấp: trình bày lại thẻ hạng

- **Hiện tại:** cả 31 cảnh có chấm hạng kết bằng một thẻ chặn màn hình (2,5 giây, `scripts/story/StoryRankCard.gd:18`) tiêu đề "KẾT QUẢ". Hạng C phát hai nốt xìu (`:6`, `:179`). Các dòng chỉ ghi giá trị của người chơi, không ghi đích (`:49-51`). "Thời gian" gồm cả các lần thua và "số lần thua" cũng bị chấm (`scripts/story/StoryRank.gd:13`, `scripts/story/missions/StoryMission.gd:193-195`), nên một lần thử lại bị phạt hai lần. Các đoạn đi bộ không cần kỹ năng cũng chấm theo tốc độ (`StoryRank.gd:55`, `:59`). Băng "QUA MÔN! Uy tín +" chỉ có ở hai cảnh Ngày 0 (`scripts/story/StoryDirector.gd:551-552`). Ngày 7 hiện chín thẻ liên tiếp.
- **Vì sao đáng sửa:** thứ cuối cùng người chơi cảm thấy sau một trận thắng vất vả là chữ C xám và một tiếng buồn.
- **Đề xuất:** (1) mọi thẻ mở bằng "QUA MÔN!" và một tiếng vui cho mọi hạng. (2) Dưới mỗi dòng ghi hạng kế cần gì ("Hạng A: dưới 1:30"). (3) Chỉ tính thời gian của lần thắng. (4) Thôi chấm hạng đoạn hành lang và gầm cầu. (5) Trong một chuỗi (các cảnh tự nối, các tầng Ngày 7) chỉ đóng dấu góc 1 giây không chặn; mỗi ngày một "bảng điểm" đầy đủ ở giường.
- **Game tham khảo:** GTA V ("Mission Passed" rồi huy chương kèm danh sách tiêu chí); Bayonetta (huy chương từng đoạn gộp vào kết quả chương).
- **Tác động / Công sức:** 4 / S. Rủi ro: bảng mốc hạng được chỉnh với thời gian tính cả lần thử lại, cần kiểm lại mốc S. Độ chắc: cao. Bản giao diện đề xuất hơi khác: giữ thẻ tới khi bấm phím (hoặc 8 giây); hai ý ghép được (thẻ đầy đủ thì chờ phím, trong chuỗi thì đóng dấu góc).

#### Nhiệm vụ 3. Người chơi bị kẹt không được giúp

- **Hiện tại:** thẻ thua có hai nút, THỬ LẠI và VỀ THẾ GIỚI MỞ (`scripts/story/StoryFail.gd:74-79`), và một dòng lý do phẳng. Độ khó nằm trong CÀI ĐẶT ĐỒ HOẠ (`scripts/GameFX.gd:312`), và với cận chiến trong truyện thì đổi xong phải tới nhiệm vụ sau mới áp dụng. Chỗ nới tay tự động duy nhất của game là ở quán trà sữa (`scripts/story/missions/MissionShop.gd:807-809`).
- **Vì sao đáng sửa:** Thường cố ý khó. Người thua trùm năm lần phải biết có chế độ dễ hơn, tìm ra nó trong cài đặt đồ họa, và vẫn có thể kẹt.
- **Đề xuất:** trong `StoryFail` (nhiệm vụ đã đếm `fails`, `StoryMission.gd:48`): từ lần thua thứ 3 thêm "THỬ LẠI Ở CHẾ ĐỘ DỄ" (áp dụng ngay, kể cả cận chiến); từ lần thứ 5 thêm "BỎ QUA ĐOẠN NÀY" (cảnh hoàn thành, không chấm hạng). Dưới lý do thêm một dòng "Mẹo:".
- **Game tham khảo:** GTA V cho "Skip" sau ba lần thua một đoạn; L.A. Noire tương tự; Yakuza hiện mẹo trên màn hình thua.
- **Tác động / Công sức:** 4 / S. Rủi ro: cảnh bị bỏ qua vẫn phải trao bằng chứng bắt buộc (E6, E7) và đặt cờ. Độ chắc: cao. Bản giao diện đề xuất mốc hơi khác (mẹo từ lần thua thứ 2, nút Dễ từ lần thứ 3) và không đề xuất nút bỏ qua.

#### Nhiệm vụ 4. Bốn chỗ thua phải chơi lại quá nhiều

- **Hiện tại:** `d5_hack`: thua kiểu nào (khí, lộ, chết ở lần đột nhập thứ hai) cũng gõ lại từ đầu với đủ giờ, tới 200 giây mỗi lần (`scripts/story/missions/MissionHack.gd:15`, `:454-459`). `d1_chase`: mất dấu ở đâu cũng chạy lại cả 55-110 giây (`MissionChase.gd:6`). Trùm đánh lại từ đầy máu: xe nâng (80-210 giây, `MissionForklift.gd`, `MissionTowerForklift.gd:5`), hai trận katana và sân thượng (`MissionDuel.gd:7`, `MissionBossSaber.gd:8`), mất điện (`MissionBossDark.gd:13`). `d0_race`, thứ đầu tiên người chơi chơi, là đồng hồ 300 giây mà người trung bình về ở 270-285 giây (`scripts/RoadManager.gd:26-29`), không điểm hồi sinh. Lời radio phát lại từ đầu mỗi lần thử (`StoryMission.gd:109`).
- **Vì sao đáng sửa:** mốc chất lượng ghi "thử lại tức thì từ một checkpoint công bằng"; đây là những chỗ chưa đạt.
- **Đề xuất:** hack: lưu checkpoint khi dẹp xong một đợt đột nhập, thử lại còn ít nhất 30 giây. Rượt: một checkpoint ở chỗ tuyến rời sân trường. Xe nâng và các trận đấu: thử lại bắt đầu ở mốc pha cuối cùng trùm đã chạm (66 % hoặc 33 %). Đua Ngày 0: một điểm hồi sinh ở cầu Rạch Hầm, hoặc cho bản truyện bắt đầu ở Nguyễn Xiển. Radio: thử lại chỉ phát các câu mang chỉ dẫn.
- **Game tham khảo:** checkpoint giữa nhiệm vụ của GTA V; God of War (2018) lưu giữa các pha của trùm.
- **Tác động / Công sức:** 4 / S mỗi chỗ (M cả cụm). Rủi ro: số lần thua của bot giảm, Thường có thể cần khó thêm chút để giữ 1-3 lần thua. Độ chắc: cao về code. Ghi chú: bản màn học ghi đồng hồ Màn 1 là 294 giây ở Thường (`RoadManager.gd:29`, `scripts/RoadEvents.gd:21-24`), bản này và bản giao diện ghi 300 giây.

#### Nhiệm vụ 5. Cơ chế mới được dạy bằng một dải phím trong lúc đang bị đánh

- **Hiện tại:** cận chiến được giới thiệu bằng một dòng năm phím (`scripts/combat/CombatData.gd:141`) lúc mở trận với ba shipper cộng hai viện binh. Súng tới sau đoạn giả ma-nơ-canh với một câu radio trong lúc bảo vệ đã bắn (`MissionYardGunfight.gd:142`). Xe nâng là một câu radio (`MissionForklift.gd:54`) và quay lại ở Ngày 7 chỉ với dòng mục tiêu. Radio của Anh Duy hiện câu thuật ngữ trước, câu "Dịch:" chỉ hiện khi câu trước gõ xong (`scripts/story/StoryRadio.gd:93`, `:154`), nên một chỉ dẫn như "Giữ [X] đứng im" tới trễ khoảng 3 giây.
- **Vì sao đáng sửa:** trận đầu kiểm tra đỡ đúng lúc, đòn nặng và hạ gục trước khi người chơi làm thử lần nào. Chết ở đó đọc thành "game không công bằng".
- **Đề xuất:** (1) rẻ nhất: câu "Dịch:" có phím thì hiện ngay, tô nổi, trong lúc câu thuật ngữ còn gõ. (2) Ba bài khởi động 30-45 giây, bỏ qua được: Chú Bảy dạy năm đòn Vovinam ở cổng trước màn rình; "bắn thử ba cái kính" trước khi bảo vệ đầu tiên vào; nâng và ném thử bằng xe nâng trước khi Alexander lao tới. (3) Ngày 7: thẻ điều khiển 2 giây ở đầu mỗi tầng đổi cách chơi (`scripts/story/StoryVillainCard.gd`).
- **Game tham khảo:** bài dạy đánh theo bước của Yakuza; võ đường của Sleeping Dogs; những trận đầu của Bully nhắc từng đòn một.
- **Tác động / Công sức:** 4 / S cho mục 1, M cho tất cả. Độ chắc: cao rằng chưa có; trung bình về độ khó của trận đầu (bot biết phím thua 1,1 lần, `StoryRank.gd:54`).

#### Nhiệm vụ 6. Không gì người chơi kiếm được làm đổi việc họ làm được, và ban ngày thì trống

- **Hiện tại:** phần thưởng chỉ là màu mũ và áo (`scripts/story/SideRewards.gd:18-31`); không có nâng cấp, kỹ năng hay đòn mới nào trong 7 ngày. Thẻ thắng hứa "Uy tín +" (`StoryDirector.gd:552`) nhưng không có chỉ số đó. Ngày 1-3, 5, 6 nhảy thẳng từ thẻ buổi sáng sang đêm. Sáu màn học bị gỡ khỏi truyện (`scripts/FreeRoam.gd:108`, `:205-206`) trong khi Kết F cần hạng S ở ba màn (`StoryDirector.gd:407`).
- **Vì sao đáng sửa:** một sinh viên đang chống cáo buộc gian lận mà không bao giờ vào lớp; thành phố ban ngày gần như không được thấy; không có lý do làm gì giữa các nhiệm vụ.
- **Đề xuất:** sau mỗi `dN_morning` ở Ngày 1-6 thêm cảnh ngắn "Buổi sáng tự do" với ba cột; chọn một là đồng hồ sang đêm. (1) "Lớp hôm nay": một màn học trong ngữ cảnh truyện (đường Ngày 0 đã dùng, `StoryDirector.launch_stage_beat`, `:517`), qua thì được một phần thưởng nhỏ và tính cho Kết F (ví dụ Roll call FAP: chữ rơi chậm 10 % ở hai màn gõ; căn tin: +20 máu tối đa; bãi xe: nitro đầy lúc xuất phát). (2) Một buổi đi chơi 20-30 giây với một đồng minh, cho phần thưởng gắn với người đó (Anh Duy: thấy viền địch qua tường ở màn lén; Linh: thêm một giây ở lựa chọn và QTE). (3) Giường: "Ngủ nướng tới tối". Biến "Uy tín" thành con số thật trên thẻ ngày. Phương án rẻ hơn (M): mỗi trùm bị hạ để lại một đòn hoặc món đồ.
- **Game tham khảo:** lịch có khung giờ và bạn đồng hành mở kỹ năng của Persona 5; lớp học của Bully.
- **Tác động / Công sức:** 5 / L (M cho phương án rẻ). Rủi ro: màn học cũ chưa qua đợt nâng chất lượng; phần thưởng làm lệch cân bằng bot. Độ chắc: cao về khoảng trống, trung bình về cách sửa. Ghi chú về "Uy tín": bản giao diện đề nghị bỏ chữ "Uy tín +", bản này và bản game tham khảo đề nghị biến nó thành chỉ số thật.

#### Nhiệm vụ 7. Bằng chứng gom xong không dùng: làm phiên kỷ luật chơi được

- **Hiện tại:** ba bằng chứng là tự động (E1, E6, E7). E2 và E3 là một cột thứ hai để đi tới bấm [E] (`StoryMissions.gd:70-74`, `StoryRoam.gd:1192-1199`). Chỉ E4 và E5 là kiếm bằng cách chơi, và cả bốn món tùy chọn đều lấy lại được bằng cách đi ngang một cái đèn lồng ban đêm (`scripts/story/StoryNightSecrets.gd:116-117`, `:163-164`). Phiên kỷ luật, cảnh cả tuần hướng tới, là một cảnh phim trong đó Anh Duy đưa bằng chứng (`scripts/cine/timelines/end_a.gd:143-146`).
- **Vì sao đáng sửa:** phần thưởng của "7 ngày minh oan" không được chơi.
- **Đề xuất:** một cảnh tương tác ngắn trước cảnh phim kết, dựng như `StoryChoice`: năm đến bảy lập luận của phía Lọ, từng cái một ("Hàng ở bến chỉ là kính cận"), người chơi đưa món bẻ được nó. Đúng: đóng dấu "TOANG!". Sai: Mr.T nói "Cái đó... không liên quan em ơi." Thiếu món nào thì lập luận đó đứng vững, đúng là lý do ra Kết D. Quá 10 giây thì Anh Duy đưa hộ, nên luật kết (`StoryDirector.evaluate_ending`, `:381`) không đổi.
- **Game tham khảo:** "Present" khi thẩm vấn chéo của Ace Attorney; cách dùng bằng chứng của L.A. Noire.
- **Tác động / Công sức:** 4 / M. Rủi ro: đứng trước các cảnh phim vừa duyệt hai lần, không được đổi chúng. Độ chắc: cao.

#### Nhiệm vụ 8. Lựa chọn chỉ đổi một cảnh phim, và thế giới quên chúng

- **Hiện tại:** các lựa chọn chỉ được đọc để chọn đuôi cảnh phim và kết (`StoryDirector.gd:156-162`, `:675-676`; `StoryRoam.gd:566`, `:748`, `:770`). Sau khi báo Phúc ở Ngày 1, Phúc vẫn nhắn như bạn thân vui vẻ ở Ngày 6 (`StoryMissions.gd:253`), vẫn chỉ dẫn qua điện thoại (`StoryRadio.gd:42`, `:48`) và đưa đồng phục (`scripts/cine/timelines/cine_d6_intro.gd:88-94`).
- **Vì sao đáng sửa:** lựa chọn mà game không nhớ thì thấy giả, và không có lý do chơi để thử nhánh kia.
- **Đề xuất:** hệ quả nhỏ, ưu tiên chữ. Báo Phúc: Mr.T đưa E2 ngay, tin nhắn của Phúc cộc lốc, Linh nói thay ở Ngày 6, khách "Như cũ!" ở quán trà sữa đến không kèm gợi ý (`MissionShop.gd:251`). Nhận vali: vali có định vị nên tầng hầm Ngày 7 báo động sẵn và thêm một tay đua. Lượt chơi thứ hai: kẻ gọi 3 giờ sáng mở bằng "Lại là mày à?".
- **Game tham khảo:** Undertale (nhân vật nhớ việc người chơi làm, cả qua các lượt chơi).
- **Tác động / Công sức:** 3 / S cho biến thể chữ, M nếu kèm hai công tắc lối chơi. Độ chắc: cao.

#### Nhiệm vụ 9. Ngày 7 là chín nhiệm vụ chấm hạng không có khoảng nghỉ

- **Hiện tại:** tầng kế bắt đầu 0,05 giây sau khi tầng trước xong (`scripts/story/StoryTower.gd:346-348`, `:415`), chen giữa là một thẻ hạng. Sáu cách điều khiển trong khoảng 7-19 phút.
- **Vì sao đáng sửa:** cường độ đỉnh liên tục thành tiếng ồn, miếng hài của các phản diện quay lại không có chỗ rơi.
- **Đề xuất:** giữa các tầng, một chuyến thang máy chơi được 10-15 giây: đi lại, emote, hồi máu, nghe Anh Duy và Lọ cãi nhau qua loa. Nhạc thang máy ngượng nghịu sau trận đánh là đúng chất "Nobody"; cần một ô nhạc mới của bạn (không có file thì im lặng và một tiếng "ding"). Bỏ qua được.
- **Game tham khảo:** chuyến thang máy có đồng đội tán gẫu của Mass Effect; các trận cuối dài của Yakuza có nghỉ giữa đoạn.
- **Tác động / Công sức:** 3 / S đến M. Độ chắc: trung bình (sự mệt là suy ra từ cấu trúc).

#### Nhiệm vụ 10. Người chơi không được nói vì sao ra kết đó

- **Hiện tại:** bảng tổng kết liệt kê lựa chọn, bằng chứng, hạng (`scripts/story/StoryEndSummary.gd:99-118`) với một dòng tả kết (`scripts/story/StoryEndings.gd:16-27`), không có nguyên nhân, không gợi ý cho kết khác. Kết chưa mở hiện "???" (`scripts/story/ChapterSelect.gd:288-295`). Lời thoại Kết D đổ cho thiếu bằng chứng ("Bằng chứng chưa đủ... Còn thiếu một chút", `scripts/cine/timelines/end_d.gd:3-4`) kể cả khi đủ 7/7 mà nhận vali. Trong thứ tự xét, báo Phúc trả về Kết B trước khi xét vali hay số bằng chứng 4-6 (`StoryDirector.gd:388-391`).
- **Vì sao đáng sửa:** chơi lại để lấy kết khác cần một đích; hiện điều kiện chỉ nằm trong tài liệu thiết kế.
- **Đề xuất:** thêm dòng "Vì sao" tính từ trạng thái ("Vì đã nhận vali của Thị Lọ, sổ cái bị loại khỏi hồ sơ"). Sau lần hoàn thành đầu, mỗi kết chưa mở trong tab KẾT THÚC có một gợi ý ("Kết B: thử lựa chọn khác ở Ngày 1") và nút tua về lựa chọn đó. Cho `end_d` một câu thứ hai cho trường hợp nhận vali. Quyết định Kết B có đòi từ chối vali không.
- **Game tham khảo:** sơ đồ nhánh của Detroit: Become Human; màn hình luồng của Zero Escape.
- **Tác động / Công sức:** 3 / S. Độ chắc: cao.

#### Nhiệm vụ 11. Điện thoại im ắng: cuộc gọi lúc chạy xe và nhóm chat lớp

- **Hiện tại:** khoảng 25 tin nhắn cả tuần, gần như đều là chức năng ("Mai tính tiếp" bốn lần: `StoryMissions.gd:159`, `:209`, `:215`, `:281`). Lời radio chỉ có trong nhiệm vụ (`StoryRadio.gd:21-49`).
- **Vì sao đáng sửa:** đây là chỗ rẻ nhất để thêm tiếng cười và cảm giác trường đang sống, và nó lấp các chặng đường người chơi không bỏ qua.
- **Đề xuất:** (a) khi đã chạy về phía cột 8 giây, phát một cuộc gọi gõ chữ ngắn qua bộ gõ có sẵn (`StoryRoam.gd:495-504`): Phúc tám chuyện, Mẹ hỏi "ăn cơm chưa con", shipper gọi nhầm số. (b) Luồng thứ năm trong điện thoại, "Nhóm lớp (99+)": ba đến năm dòng mỗi ngày phản ứng theo truyện và lựa chọn.
- **Game tham khảo:** cuộc gọi lúc lái xe của GTA IV; nhóm chat của Persona 5.
- **Tác động / Công sức:** 3 / S đến M. Độ chắc: cao.

#### Nhiệm vụ 12. Mỗi nhiệm vụ một danh sách thử thách ngắn, và chơi lại không cần tua

- **Hiện tại:** mỗi cảnh chấm hạng có nhiều nhất một mục tiêu phụ (`StoryRank.gd:41-45`). Chơi lại một nhiệm vụ nghĩa là tua bản lưu từ CHỌN CẢNH rồi khôi phục sau (`scripts/story/StoryChapters.gd:334-361`).
- **Vì sao đáng sửa:** bản gốc không ghi riêng dòng này; tiêu đề của nó nêu hai ý: thêm thử thách, và chơi lại không cần tua.
- **Đề xuất:** ba thành tích có tên cho mỗi nhiệm vụ, dùng các cờ nhiệm vụ đã báo ("Paparazzi: 3 ảnh rõ, không ảnh mờ"); hiện "2/3" ở dòng CHỌN CẢNH và tính vào mở khóa tủ đồ. Sau nhiệm vụ chơi từ một lần tua, có nút "CHƠI LẠI" và "QUAY VỀ TIẾN ĐỘ" trên thẻ.
- **Game tham khảo:** danh sách thử thách của Hitman; "Replay Mission" của GTA V.
- **Tác động / Công sức:** 3 / M. Độ chắc: trung bình.

#### Nhiệm vụ: lời thoại và miếng hài (gộp)

Giọng nhất quán và thường buồn cười. Các câu nên giữ: "Tên dài hơn hợp đồng", "Lương có năm triệu thôi mà!", "Xe đó còn 11 kỳ trả góp. Có ngã thì ngã nhẹ giùm thầy", "Tiền mới rửa mà", "Ma mà cũng chuyển khoản?". Gợi ý chỉnh nhẹ:

- Thẻ ngày: "Hôm nay chắc yên bình..." giống nhau cả 7 sáng (`cine_day_start.gd:47`); cho nó mòn dần qua các ngày.
- Cuộc gọi 3 giờ sáng lặp một câu sáu lần (`StoryCall.gd:66-67`); leo thang miếng hài.
- "Còn cái nịt" dùng khoảng tám lần; giữ câu chốt Ngày 6 và câu cuối Kết E.
- Bốn tin "mai tính tiếp" lúc đi ngủ: đổi thành mỗi đêm một câu đùa.
- Linh là đồng minh mờ nhạt nhất, được giới thiệu bằng đúng một câu "Tao là Linh, bạn Phúc": cho cô một thói quen lời nói, ví dụ chấm mọi thứ trên thang 10.
- Ba câu hỏi lựa chọn kể lại cảnh vừa xem; rút còn đúng thế khó.
- Lý do thua phẳng ("Bị chém gục rồi!"): hai ba câu xoay vòng kèm mẹo.
- Radio Ngày 7: Lọ chế giễu qua loa 30 giây sau khi bị hạ (`scripts/story/CastD7.gd:56`); biến thành băng thu sẵn. Câu radio trong nhiệm vụ nhanh dài 90-100 ký tự; giới hạn khoảng 60.
- `cine_d4.gd:101-102`: hai câu giải thích liền nhau không có miếng hài.
- "Số lạ" không bao giờ lộ danh tính; quyết định có chủ đích.

### 4.5 Giao diện, trải nghiệm, nhập môn (`ux.md`)

Trả lời nhanh của reviewer: 10 phút đầu không có móc câu; HUD đẹp nhưng khi đi tự do hiện vài thứ vô nghĩa và thiếu đúng thứ bạn cần (đi đâu, bao xa); có 12 cài đặt nhưng thiếu bốn thứ người chơi PC tìm đầu tiên; "Giảm hù dọa" làm kỹ; tự lưu theo cảnh vững nhưng tạm dừng, thoát và sao lưu còn hở; chưa có cấu trúc đa ngôn ngữ. Viết tắt đường dẫn của bản gốc được ghi đầy đủ ở đây.

#### Giao diện 1. Đi tự do trong truyện không chỉ tới mục tiêu kế

- **Hiện tại:** cảnh kế là một cột hồng cao 5 m (`scripts/story/StoryRoam.gd:281-321`, cao ở `:292`). Chỉ dẫn duy nhất: một chấm radar dính mép khi xa hơn 170 m, không có khoảng cách (`scripts/ui/ViceRadar.gd:314-317`); một chấm 5 px không nhãn trên bản đồ (`StoryRoam.gd:350-354`, `scripts/FreeRoam.gd:2321-2324`); câu mục tiêu 15 px nghiêng ở góc phải trên (`scripts/ui/ViceHUD.gd:185-190`). Ba thứ trên HUD lại chỉ đi chỗ khác: radar luôn vẽ tuyến BE6 tới FPTU cố định (`FreeRoam.gd:1257`), góc trái trên luôn hiện khoảng cách tới cổng trường (`FreeRoam.gd:1351`), chú giải bản đồ giải thích điểm vào màn học mà chế độ truyện không dựng (`FreeRoam.gd:2342`). Chạy xe vào cột thì không có gì xảy ra, không lời nhắc (`StoryRoam.gd:1154`, `:1204`). Game đã có sẵn công cụ: `RouteGuide` và `OffscreenMarkers` chỉ dùng trong nhiệm vụ và hai việc phụ.
- **Vì sao đáng sửa:** mục tiêu xa tới 5,5 km và bạn đã nói chỉ dẫn quan trọng ("tôi còn chả tìm thấy chúng"). Ngày nào cũng bắt đầu và kết thúc bằng một chuyến như vậy.
- **Đề xuất:** Bước A (S): thêm khoảng cách vào dòng mục tiêu, cập nhật 2 lần mỗi giây; theo dõi cột bằng `OffscreenMarkers.make(ui, player).track(marker, "goal", title)`; đổi cột thành tia mảnh cao 60-80 m mờ dần lên trên; thôi vẽ tuyến BE6 cố định trong truyện; trong vòng mà đang ngồi xe thì hiện "[F] xuống xe để bắt đầu". Bước B (M): đồ thị đường dựng một lần từ `MapData.roads()` trong `AStar2D`, đưa kết quả cho `ViceRadar.guide_route` (`ViceRadar.gd:58-63`) và bản đồ; khi lái thì bọc thành `DriftCourse` cho mũi tên `RouteGuide` như `SideDelivery.route_course` (`scripts/story/SideDelivery.gd:128`). Gợi ý khi kẹt: sau 90 giây không tới gần hơn thì nháy lại mục tiêu.
- **Game tham khảo:** GTA V (chấm đích ghim ở mép bản đồ nhỏ cộng tuyến tính lại trên mạng đường); Sleeping Dogs (mũi tên sơn trên đường); Yakuza (ghim mục tiêu có số mét).
- **Tác động / Công sức:** 5 / S cho bước A, M cho bước B. Rủi ro: đường OSM có thể không chung nút chính xác, cần sai số bắt điểm và kiểm BE6, campus, cầu Rạch Hầm có nối nhau. Độ chắc: cao rằng chỉ dẫn chưa có; chưa kiểm chấm ở mép radar dễ đọc cỡ nào khi chơi.

#### Giao diện 2. Màn coi thi: [S] vừa đi lùi vừa chụp ảnh

- **Hiện tại:** `scripts/StageExtra_EOSExam.gd:550-552` chụp ảnh bằng [S] khi CCTV tắt; `:625` đi lùi bằng cùng phím. Ảnh giới hạn 8 tấm (`:802`), tấm phí làm chớp màn hình và kêu tiếng chụp (`:807-808`, `:818-819`). Dòng nhắc liệt kê cả hai công dụng cạnh nhau (`:513`). Đây là nhiệm vụ thứ hai của truyện (`d0_exam`, `scripts/story/StoryMissions.gd:86`).
- **Vì sao đáng sửa:** lùi khỏi một cái bàn là đốt ảnh bằng chứng và chớp trắng; người chơi không hiểu vì sao.
- **Đề xuất:** chuyển chụp ảnh sang kiểu màn rình đang dùng: chuột phải (hoặc [Q]) giơ máy, [E] hoặc chuột trái chụp (`scripts/story/missions/MissionStakeout.gd:720`). Cập nhật dòng nhắc và `CONTROLS_GUIDE` (`scripts/StageManager.gd:70`).
- **Game tham khảo:** Dead Rising và Spider-Man đều đặt máy ảnh ở ngắm cộng bắn, không bao giờ ở phím di chuyển.
- **Tác động / Công sức:** 3 / S. Rủi ro: test bot của màn bấm [S]. Độ chắc: cao (bản màn học tự tìm ra cùng lỗi và chấm tác động 4 cho cả cụm sửa Extra).

#### Giao diện 3. Tạm dừng, thoát và cảnh phim làm mất phím và tiến độ

- **Hiện tại:** tạm dừng thả chuột (`StageManager.gd:367`), tiếp tục không bắt lại (`StageManager.gd:378-383`); đòn chỉ ăn khi chuột được bắt (`scripts/combat/PlayerCombat.gd:1129`, `:1139`), nên cú click đầu sau tạm dừng bị tiêu vào việc bắt chuột. `StoryFail` đã làm đúng việc này (`scripts/story/StoryFail.gd:108-109`). "THOÁT GAME" nằm ngay dưới "VỀ MENU CHÍNH" và thoát luôn (`StageManager.gd:499-500`), bỏ qua bước tự lưu vị trí mà đường về menu có chạy (`StageManager.gd:158-161`). Không tạm dừng khi cửa sổ mất focus. Cảnh phim không tạm dừng được: [Esc] chỉ là giữ để bỏ qua (`StageManager.gd:343`, `scripts/cine/SkipHold.gd:10`). Menu tạm dừng không có "chơi lại nhiệm vụ" hay "checkpoint gần nhất", không nhắc mục tiêu.
- **Vì sao đáng sửa:** đây là những lúc người chơi PC chấm một bản game; từng cái nhỏ, cộng lại thành "chưa xong".
- **Đề xuất:** trong `StageManager`: nhớ `Input.mouse_mode` khi tạm dừng và trả lại khi tiếp tục; tạm dừng khi mất focus; hỏi trước khi thoát và gọi `on_leave_to_menu()` trước; thêm dòng mục tiêu dưới "TẠM DỪNG" và "THỬ LẠI TỪ CHECKPOINT" khi một `StoryMission` đang chạy. Trong `CinePlayer`: chạm [Esc] mở thẻ nhỏ "TIẾP TỤC / BỎ QUA" và giữ đồng hồ; giữ [Enter] vẫn là bỏ qua nhanh.
- **Game tham khảo:** GTA V và Yakuza (Start tạm dừng cảnh phim và đưa "Skip" ở đó).
- **Tác động / Công sức:** 4 / S. Rủi ro: trả lại chuột không được làm bắn một cú đấm. Độ chắc: cao.

#### Giao diện 4. Cài đặt: thiếu bốn thứ người chơi PC tìm đầu tiên

- **Hiện tại:** có sẵn (`scripts/GameFX.gd:84-116`): chất lượng 3 mức, toàn màn hình, phong cách hình, "Vệt sáng", "Viền sáng nhân vật", "Giảm hù dọa", "Hù dọa ngẫu nhiên", "Chế độ Dễ" và bốn thanh âm lượng. Vấn đề: bảng tên là "CÀI ĐẶT ĐỒ HOẠ" (`scripts/MainMenu.gd:237`, `:351`) nhưng chứa cả độ khó, hù dọa, âm thanh; "Vệt sáng" không làm gì (`GameFX.gd:383-391`, `scripts/ViceStyle.gd:180`); game mở ở cửa sổ 1280x720 (`project.godot:18-19`) và tỉ lệ kéo giãn để mặc định "keep" (`project.godot:20`) nên màn 16:10 hoặc siêu rộng có viền đen.
- **Vì sao đáng sửa:** người tìm chế độ dễ hơn sẽ không mở "đồ họa"; các phàn nàn đầu tiên về một bản PC thường là độ nhạy, giới hạn khung hình và tỉ lệ độ phân giải.
- **Đề xuất:** đổi tên thành "CÀI ĐẶT" với bốn tab (Hiển thị, Âm thanh, Điều khiển, Lối chơi) và thêm, theo thứ tự: (1) độ nhạy chuột, đảo Y (`scripts/ThirdPersonController.gd:83`, `scripts/horror/HorrorKit.gd:37`); (2) giới hạn khung hình 30 / 60 / tắt và V-Sync; (3) độ rung và độ chớp 0-100 % (47 chỗ gọi rung và 63 chỗ gọi chớp đi qua vài điểm nghẽn: `GameFX.gd:606`, `:635`, `scripts/camera/CameraDirector.gd:156`, `scripts/camera/BikeCamRig.gd:152-157`); (4) tỉ lệ dựng hình 3D 50-100 %; (5) một phím bàn phím cho vòng chọn vũ khí (`scripts/weapons/RadialWheel.gd:263`, `scripts/weapons/WeaponWheel.gd:10`); (6) tỉ lệ "expand" và toàn màn hình ở lần chạy đầu; (7) góc nhìn và "giảm hiệu ứng tốc độ". Về sau: đổi phím cho khoảng 12 hành động (M), tay cầm (L), ngôn ngữ (L).
- **Game tham khảo:** "Game Accessibility Guidelines" xếp điều khiển rung và chớp vào mức cơ bản.
- **Tác động / Công sức:** 4 / S cho mục 1-6 cộng các tab (một đến hai ngày). Rủi ro: "expand" có thể lộ bố cục giả định đúng 16:9; kiểm bản đồ và thẻ tạm dừng ở 16:10 và 21:9. Độ chắc: cao về cái có và thiếu; chưa kiểm hình ở 16:10. Ghi chú: mục (7) cho phép giảm hiệu ứng tốc độ, trong khi bản cảm giác điều khiển đề nghị thêm vạch tốc độ; hai ý đi cùng nhau được nếu vạch tốc độ nằm sau công tắc này.

#### Giao diện 5. Thẻ hạng biến mất sau 2,5 giây, thẻ thua không bao giờ giúp

- **Hiện tại:** `StoryRankCard` giữ 2,5 giây rồi tự đóng (`scripts/story/StoryRankCard.gd:17`, `:118-123`); hiện chữ cái và tới năm dòng giá trị nhưng không có đích của hạng kế, dù các ngưỡng nằm ngay cạnh (`scripts/story/StoryRank.gd:50-90`); không nhắc các món tủ đồ mà hạng S mở (`scripts/story/SideRewards.gd:18-31`). `StoryFail` hiện tiêu đề, một dòng lý do, "THỬ LẠI" và "VỀ THẾ GIỚI MỞ" (`StoryFail.gd:74-79`); không đếm lần thua, không mẹo, không nhắc "Chế độ Dễ".
- **Vì sao đáng sửa:** hạng là cái móc để chơi lại; thẻ đọc không kịp thì không tạo được động lực. Người thua ba lần mà không biết có Dễ thì bỏ chơi.
- **Đề xuất:** thẻ hạng giữ tới khi bấm phím (hoặc 8 giây); cạnh mỗi dòng là giá trị cần cho hạng kế, tô nổi dòng yếu nhất; một dòng cuối "Hạng S: 3/9 · mở khóa tiếp theo: Mũ đen nhám". Thẻ thua: từ lần thua thứ hai trên cùng cảnh có một dòng mẹo; từ lần thứ ba có nút "CHUYỂN SANG CHẾ ĐỘ DỄ" gọi `GFX.set_easy_mode(true)`.
- **Game tham khảo:** màn hình qua nhiệm vụ của GTA V liệt kê từng yêu cầu huy chương vàng; Yakuza và Uncharted đề nghị hạ độ khó sau nhiều lần chết.
- **Tác động / Công sức:** 4 / S. Rủi ro: việc giữ thẻ không được chặn cảnh phim "sau" vô hạn. Độ chắc: cao.

#### Giao diện 6. HUD khi đi tự do hiện vài thứ vô nghĩa

- **Hiện tại:** tiền "00001250 CV" cỡ 34 px luôn bật (`ViceHUD.gd:177`), chỉ kiếm được từ màn học cũ và không tiêu được. "FPS n · Cổng FPTU n m" luôn hiện, cả trong truyện (`FreeRoam.gd:1217`, `:1351`). Dải hai dòng chín phím không bao giờ tắt (`FreeRoam.gd:76`, `:1207-1210`). Có khả năng chồng nhau ở góc phải trên: cột chữ bắt đầu ở y 24, bảng vũ khí cố định ở y 168 (`scripts/weapons/WeaponHUD.gd:16`), thông báo điện thoại ở y 176 (`StoryRoam.gd:424`). Băng thắng ghi "QUA MÔN! Uy tín +" mà truyện không có chỉ số uy tín (`scripts/story/StoryDirector.gd:552`).
- **Vì sao đáng sửa:** chỗ trên màn hình và sự chú ý dành cho các con số chết, còn mục tiêu là chữ nhỏ nhất.
- **Đề xuất:** trong truyện: ẩn tiền cho tới khi nó có tác dụng (hoặc cho nó tác dụng, việc đó thuộc reviewer lối chơi); FPS chỉ hiện ở bản debug; dải phím mờ sau 20 giây; đưa thẻ ngày và mục tiêu lên góc trái trên cỡ 18 px kèm khoảng cách; xếp bảng vũ khí vào cùng cột; bỏ "Uy tín +".
- **Game tham khảo:** Sleeping Dogs và GTA V chỉ giữ bản đồ nhỏ khi dạo; tiền, vũ khí, mức truy nã hiện khi thay đổi rồi mờ.
- **Tác động / Công sức:** 3 / S. Độ chắc: cao về các phần tử chết; trung bình về chỗ chồng nhau (tính từ cỡ chữ, cần một ảnh chụp).

#### Giao diện 7. Mười phút đầu: không móc câu, và nhiệm vụ đầu có thể phí năm phút

- **Hiện tại:** menu, tạo nhân vật sáu dòng (`scripts/story/CharacterCreator.gd:13`); thế giới dựng trong `FreeRoam._ready` không có thẻ tải (`FreeRoam.gd:181-234`; ngân sách test 15 giây, `tests/test_free_roam.gd:32`); cảnh hài 8 giây (`scripts/cine/timelines/cine_d0_wake.gd:18`); thẻ 3 giây rồi màn đua cũ: 5,5 km với đồng hồ 300 giây (`scripts/RoadManager.gd:29`), drift, sát nút, đèn đỏ, ổ gà được dạy bằng một băng chữ hiện 4,5 giây (`scripts/HUDManager.gd:149`), hết giờ là "ABSENT" và đua lại từ đầu (`HUDManager.gd:467-474`, `:584-585`); màn coi thi 90 giây; chạy 5,5 km về BE6 không có gì trên đường; giường, cảnh hù 22 giây, cuộc gọi, rồi mới tới email và thẻ tên "TOOL ĐEN" (`scripts/story/StoryIntroCards.gd:24`). Cộng lại là khoảng phút 12-15.
- **Vì sao đáng sửa:** bạn từng nói truyện "không cuốn". Trong 15 phút đầu người chơi chưa biết truyện nói về gì, và việc đầu tiên được giao là việc tính giờ dài nhất của Ngày 0.
- **Đề xuất:** mở đầu lạnh (S đến M): 15-25 giây trước hoặc ngay sau màn tạo nhân vật, cắt từ cảnh có sẵn (đòn kết thúc trên sân thượng, ô `seg_d7_finisher`), kết bằng "7 NGÀY TRƯỚC". Màn đua Ngày 0 không thua cứng trong truyện: tới trễ vẫn qua với hạng C và một câu mắng. Dạy từng bước trong 40 giây đầu, mỗi lần một lời nhắc ([W], rồi [Space] drift, rồi "lách sát xe"). Thẻ tải có ngày và một mẹo xoay vòng (`StageManager.go_to_roam`). Bỏ chuyến về nhà trống của Ngày 0.
- **Game tham khảo:** Yakuza 0 và Uncharted 2 mở giữa hành động rồi cắt lùi; phần mở đầu của GTA V dạy mỗi lời nhắc một động tác.
- **Tác động / Công sức:** 5 / M. Rủi ro: mở đầu lạnh phải tôn trọng "Giảm hù dọa" và nhân vật người chơi vừa tạo (dùng cảnh xa hoặc bóng đen, hoặc phát sau khi tạo nhân vật). Độ chắc: cao về trình tự, trung bình về số phút; chưa kiểm thời gian tải thật.

#### Giao diện 8. Bản đồ là một bức ảnh, việc phụ vô hình trên đó

- **Hiện tại:** `RoamMap` là một ảnh phóng cố định cả hành lang 5,5 km ở khoảng 0,2 px mỗi mét (`FreeRoam.gd:2082`, `:2152`), bỏ qua chuột (`FreeRoam.gd:1229`). Chú giải giải thích nguồn mặt bằng OpenStreetMap với Microsoft (`FreeRoam.gd:2333`), là mối bận tâm của người làm game. Việc phụ chỉ là chấm radar trong 300 m. Tab "Nhiệm vụ" của điện thoại chỉ có mục tiêu hiện tại (`scripts/story/StoryPhone.gd:207-220`); điện thoại chỉ dùng chuột (`StoryPhone.gd:92`).
- **Vì sao đáng sửa:** nội dung chỉ hiện trong 300 m thì tìm thấy nhờ may.
- **Đề xuất:** bản đồ: lăn chuột phóng hai ba nấc, kéo để trượt, mở ra lấy người chơi làm tâm; biểu tượng kèm nhãn một chữ cho cột truyện, giường, xe và mọi việc phụ đang mở; chuột phải đặt điểm đến dùng tuyến của phát hiện 1; chuyển chú giải mặt bằng xuống phần ghi công. Điện thoại: tab "Việc phụ" có kỷ lục và nút "Chỉ đường"; phím số 1-5 đổi tab.
- **Game tham khảo:** bản đồ tạm dừng của GTA V; Yakuza liệt kê chuyện phụ kèm ghim khi đã nghe tới.
- **Tác động / Công sức:** 4 / M. Độ chắc: cao.

#### Giao diện 9. An toàn bản lưu: một ô, không sao lưu xoay vòng, lần tua thứ hai ghi đè bản sao đầu

- **Hiện tại:** một ô lưu, ghi tại chỗ bằng `ConfigFile.save` (`StoryDirector.gd:31`, `:330-340`). File không đọc được thì chỉ ẩn "TIẾP TỤC" không lời nào (`StoryDirector.gd:344-357`, `MainMenu.gd:458-464`), và "CỐT TRUYỆN" khi đó bắt đầu truyện mới mà không hỏi ghi đè (`MainMenu.gd:514-518`). Một lần tua sao bản lưu hiện tại ra một file dự phòng và ghi đè bản dự phòng trước (`scripts/story/StoryChapters.gd:339-340`); hộp thoại vẫn nói "Tiến độ hiện tại được lưu lại, có thể quay về" (`scripts/story/ChapterSelect.gd:27`, `:329-334`). Đã có sẵn thứ giảm nhẹ: ảnh chụp theo cảnh trong `story_chapters.cfg` thường cho tua về cảnh xa nhất.
- **Vì sao đáng sửa:** hiếm, nhưng mất là mất hàng giờ.
- **Đề xuất:** ghi ra `story_save.cfg.tmp` rồi đổi tên; giữ file trước làm `.bak`. Khi tải lỗi, thử `.bak`, rồi đề nghị "Bản lưu bị lỗi. Khôi phục từ cảnh gần nhất: <tên cảnh>?". Khi tua, không thay một bản dự phòng đang ở xa hơn trong chuỗi so với bản lưu hiện tại.
- **Game tham khảo:** kiểu sao lưu xoay vòng thông dụng (Hades, Stardew Valley).
- **Tác động / Công sức:** 3 / S. Độ chắc: cao về đường code; chưa kiểm Windows xử lý đổi tên đè lên file đang mở thế nào. Bản kỹ thuật tự tìm ra cùng vấn đề (T7).

#### Giao diện 10. Ngày nào cũng kết bằng một chuyến dài về nhà, không bỏ qua được

- **Hiện tại:** cảnh cuối mỗi ngày là "Về BE6 ngủ" (`StoryMissions.gd:92`, `:132`, `:157`, `:183`, `:207`, `:245`, `:278`), thường từ campus cách 5,5 km. [F] chỉ gọi được xe nếu nó chưa từng được đỗ (`FreeRoam.gd:932-937`).
- **Vì sao đáng sửa:** bảy chuyến trống bắt buộc với người "ít thời gian".
- **Đề xuất:** khi cảnh hiện tại là cảnh đi ngủ, điện thoại hiện "Gọi xe về BE6": mờ màn hình, một thẻ đùa một dòng, người chơi đứng ở cột BE6. Chạy xe vẫn là mặc định. Cho [F] mang xe tới khi nó đỗ xa hơn 150 m và khuất tầm nhìn.
- **Game tham khảo:** taxi "skip trip" của GTA IV và V, Sleeping Dogs.
- **Tác động / Công sức:** 3 / S. Rủi ro: phải từ chối khi đang bị truy nã (`StoryRoam.gd:1132-1136`). Độ chắc: cao.

#### Giao diện 11. Khoảng trống về sự dễ chịu ngoài phần hù dọa

- **Hiện tại:** ba lựa chọn quyết định kết tự chọn sau 10 giây (`scripts/story/StoryChoice.gd:25`), đồng hồ chạy theo giờ thật, không tạm dừng được, và một lựa chọn kết thúc truyện ngay. Cảnh báo đòn ngoài màn hình phân biệt đỡ được với không đỡ được chỉ bằng màu (`scripts/combat/CombatHUD.gd:361-373`, `:30`, `:37`). Email đình chỉ khoảng 150 ký tự gõ trong 1,3 giây và bị đóng dấu đè sau 1,2 giây (`StoryIntroCards.gd:17-18`). Phần tốt: QTE kiếm đã tha phím sai (`scripts/combat/swords/SwordQTE.gd:20-21`).
- **Vì sao đáng sửa:** (theo nguyên tắc mà reviewer dẫn) không dựa vào riêng màu sắc, và giới hạn thời gian đọc nên là tùy chọn.
- **Đề xuất:** công tắc "Không giới hạn thời gian lựa chọn" trong tab Lối chơi, và luôn dừng đếm khi cửa sổ mất focus; cho cảnh báo đòn không đỡ được một hình khác (mũi tên kép hoặc dấu chéo) ngoài màu đỏ; giữ email tới khi gõ xong cộng 2,5 giây hoặc tới khi bấm phím.
- **Game tham khảo:** Game Accessibility Guidelines, mức cơ bản.
- **Tác động / Công sức:** 3 / S. Rủi ro: câu hài khi hết giờ đáng giữ, nên mặc định vẫn bật giờ. Độ chắc: cao.

#### Giao diện 12. Sáu dải phím viết tay và 302 chỗ đọc phím thô

- **Hiện tại:** phím được đọc bằng mã thô trong 52 file (302 chỗ); chỉ di chuyển và xe dùng hành động (`ThirdPersonController.gd:224-239`, `scripts/PlayerBike.gd:262-278`). Lời nhắc là chuỗi riêng theo từng chế độ: `FreeRoam.gd:74-77`, `scripts/combat/CombatData.gd:141`, `scripts/combat/bike/BikeCombatData.gd:276`, `scripts/combat/bike/DriftDuel.gd:114`, `scripts/horror/HorrorHUD.gd:11`, `scripts/combat/boat/BoatData.gd:87`. Bảng "ĐIỀU KHIỂN" trong menu tạm dừng liệt kê cả 13 dòng cỡ 11 px, màn học cũ đứng trước (`StageManager.gd:62-76`, `:469-479`). [Ctrl], [Space], [Shift] giữ một ý xuyên suốt (hạ thấp, né, đi nhanh). Chỗ dễ vấp: [S] ở màn coi thi; chụp ảnh là [S] ở màn coi thi nhưng giơ máy rồi [E] ở màn rình; [F] là đèn pin trong kinh dị và là xe khi đi tự do; [B] là vòng emote khi đi bộ và là còi thứ hai trên xe (`PlayerBike.gd:266`).
- **Vì sao đáng sửa:** (bản gốc nêu) đây cũng là bước một của đổi phím và tay cầm.
- **Đề xuất:** một bảng `Keys.gd` (mã hành động, phím, nhãn) và một dải `KeyHints` nhận mã chế độ: vẽ nhiều nhất năm phím, hiện đủ trong 20 giây đầu của một chế độ rồi thu lại. Bảng tạm dừng mở sẵn ở dòng của chế độ hiện tại.
- **Game tham khảo:** GTA V và Yakuza: một thành phần nhắc phím ở góc dưới, đổi theo ngữ cảnh.
- **Tác động / Công sức:** 3 / M. Rủi ro: thay đổi cơ học trên diện rộng; làm từng chế độ, test đang bấm phím thô. Độ chắc: cao.

#### Giao diện 14. Giao diện có màu Vice nhưng chưa có giọng riêng

- **Hiện tại:** mọi tiêu đề dùng phông dự phòng của engine, nghiêng và đậm bằng code (`GameFX.gd:1166-1178`); không có file phông nào. Menu chính cho mỗi nút một màu nhấn khác nhau (`MainMenu.gd:217-242`); nền là campus lúc rạng đông (`MainMenu.gd:61`). Chữ cũ: phụ đề "ĐƯỜNG ĐẾN TRƯỜNG" (`MainMenu.gd:204`), nhãn "v4 · cốt truyện TOOL ĐEN (Ngày 0)" (`MainMenu.gd:254`), nút chết "CHỌN MÀN [M]" (`HUDManager.gd:114-116`). Bốn bề mặt kết quả với bốn bố cục.
- **Vì sao đáng sửa:** (bản gốc dẫn Persona 5) cùng hai màu, một kiểu chữ, một độ nghiêng là thứ làm game đọc thành một khối.
- **Đề xuất:** một phông tiêu đề có dấu tiếng Việt theo giấy phép SIL Open Font License: "Pacifico" hoặc "Lobster" (kiểu chữ viết), "Bungee" hoặc "Anton" (khối); cần bạn cho phép tải, và kiểm dấu trên "ĐỨNG IM!" và "KẾT QUẢ". Luật hai màu: hồng cho hành động, xanh lơ cho thông tin, vàng chỉ cho cảnh báo. Nền menu là BE6 ban đêm. Một khung thẻ chung cho thắng, hạng, thua.
- **Game tham khảo:** Persona 5; menu của chính Vice City (một chữ ký kiểu viết tay, hồng trên đen).
- **Tác động / Công sức:** 3 / S cho sửa chữ và màu, M nếu kèm phông và thẻ chung. Rủi ro: OFL không phải CC0, bạn phải đồng ý; phông chữ viết khó đọc dưới khoảng 24 px. Độ chắc: trung bình (đánh giá hình ảnh từ code).

#### Giao diện: mục nhỏ

- Phát hiện 13, ngôn ngữ thứ hai (tác động 2 hôm nay, công sức L): không có `tr()`, không có file dịch; khoảng 2.650 chuỗi tiếng Việt (82.000 ký tự) trong 195 script, bảy scene cũng chứa chữ. Menu và HUD là M; cả game là L và phần lớn là viết lại miếng hài. Đề xuất: chưa làm gì; nếu quyết định chia sẻ game thì dùng `tr()` cho chuỗi mới từ hôm đó, trích một file POT lấy tiếng Việt làm khóa, dịch menu và HUD trước, phụ đề sau cùng. Độ chắc: trung bình.

### 4.6 Âm thanh (`audio.md`)

Reviewer không nghe được game; mọi nhận xét về việc một tiếng "nghe thế nào" là suy ra từ công thức tổng hợp. Thứ duy nhất được đo là độ to các file nhạc của bạn, bằng `ffmpeg ebur128`. Kết luận chung: "đường ống" âm thanh tốt (tải trên luồng phụ, chuyển mờ, chuỗi thay thế cho mọi tiếng, trộn kinh dị cẩn thận, giọng nói theo dấu thanh tiếng Việt). Cái thiếu là mọi thứ không gắn với một khoảnh khắc dựng sẵn. Đường dẫn trong bản gốc viết tắt, ở đây ghi đủ.

#### Âm thanh 1. Tiếng đánh và tiếng vũ khí không bao giờ đổi giữa các lần phát

- **Hiện tại:** mọi nhóm phát âm trong lối chơi phát một tiếng với luồng cố định và không đụng `pitch_scale`: `scripts/combat/Impact.gd:552-585`, `scripts/combat/PlayerCombat.gd:1192-1210`, `scripts/combat/guns/GunFight.gd:446-459`, `scripts/weapons/WeaponDirector.gd:474-482`. Mỗi tiếng là một mẫu dựng từ một hạt giống cố định (ví dụ `punch`, `scripts/weapons/WeaponAudio.gd:81`).
- **Vì sao đáng sửa:** chuỗi ba đòn là cùng một tiếng thịch ba lần; một băng đạn là một mẫu mười hai lần. Tai nghe ra đó là máy, và là phần lớn lý do đòn thấy phẳng.
- **Đề xuất:** một hàm chung (ví dụ `scripts/fx/SfxVary.gd`) đặt cao độ và âm lượng ngẫu nhiên theo loại: va chạm thân và tiếng vút cộng trừ 1,5 nửa cung và 1,5 dB; tiếng súng cộng trừ 0,7 nửa cung; tiếng ngân cộng trừ 0,3; dấu trúng và UI không đổi. Ba biến thể cho sáu tiếng lặp nhiều nhất (`punch`, `thud`, `body`, `whoosh_hit`, `shot_pistol`, `staff_hit`). Thang chuỗi: đòn thứ n cao hơn đòn trước một nửa cung, đòn kết thúc hạ một quãng tám. Không đụng cảnh phim.
- **Game tham khảo:** bài nói "Art of Screenshake" của Vlambeer (Nuclear Throne); Peggle (mỗi chốt trúng lên một bậc thang âm).
- **Tác động / Công sức:** 4 / S. Rủi ro thấp. Độ chắc: cao rằng không có biến thể; trung bình về mức cải thiện (chưa nghe).

#### Âm thanh 2. Độ to của nhạc trải rộng 22 LU, code chỉ có một chỗ chỉnh tay

- **Hiện tại:** mức riêng theo bài duy nhất trong code là `SLOT_DB = {"mission_canteen": -6.0}` (`scripts/MusicDirector.gd:53`). Đo trên 94 file game chọn: nhỏ nhất `stage3_classroom` -25,4 LUFS, trung vị khoảng -11,5, to nhất `night_escape` -3,4. Ví dụ nghe liền nhau: tòa nhà đêm đi từ -14,5 (lén) qua -11,2 (căng) và -14,7 (rượt) tới -3,4 (thoát), tức nhạc rượt nhỏ hơn nhạc căng và đoạn thoát nhảy 11 LU; bến Ngày 3 đi -17,5, -15,9, -5,6, -10,7. 52 trên 94 file có đỉnh trên 0 dBTP, nhưng theo reviewer vấn đề thật là độ trải, không phải vỡ tiếng.
- **Vì sao đáng sửa:** người chơi phải tự vặn âm lượng; hiệu ứng cân với bài này bị bài sau nuốt.
- **Đề xuất:** một công cụ cạnh `tools/music/beatfit.py` đo từng file và ghi `user://music/_gains.cfg`: mức bù đưa mỗi ô về -14 LUFS, có trần để đỉnh thật dưới -1 dBTP. Một hàm đọc `CineAudio.slot_gain_db(slot)` áp ở mọi nơi đặt mức nhạc (`MusicDirector.gd:390`, `scripts/cine/CinePlayer.gd:530`, `scripts/story/NightMusic.gd:87`...). `tools/check_owner_media.gd` cảnh báo khi một file chưa có mức bù. Ba bài rất nhỏ có dải động rộng: chấp nhận ở khoảng -18 LUFS hoặc mã hóa lại ba bài đó.
- **Game tham khảo:** các đài radio của GTA cân về một đích; dịch vụ nghe nhạc dùng thẻ bù theo bài (ReplayGain).
- **Tác động / Công sức:** 4 / S. Rủi ro: nhạc sau khi cân nhỏ hơn các bài to nhất hiện nay, có thể cần nâng mức Nhạc mặc định. Độ chắc: cao (có đo); LUFS là mô hình, chưa kiểm cảm nhận.

#### Âm thanh 3. Nhân vật đi bộ không phát ra tiếng nào

- **Hiện tại:** `scripts/ThirdPersonController.gd` không có tham chiếu âm thanh nào, và tín hiệu `landed(kind, drop)` không ai nghe. Trong khi đó hai hệ đã tính tiếng bước của người chơi vang xa cỡ nào: `scripts/combat/guns/GunFight.gd:383-390` và `scripts/horror/HorrorKit.gd:32-34` (đi 3 m, chạy 6 m, nước rút 10 m). Địch nghe được bước chân mà người chơi không nghe được.
- **Vì sao đáng sửa:** bước chân là phản hồi thường trực của game đi bộ; ở màn lén và kinh dị nó còn cho biết mình đang ồn cỡ nào.
- **Đề xuất:** bộ cộng sải chân trong bộ điều khiển (quãng đường trên sàn chia sải: đi 0,7 m, chạy 1,1 m, nước rút 1,6 m). Bề mặt lấy từ vị trí: nhựa hoặc bê tông, gạch, cỏ, kim loại. Bốn biến thể mỗi bề mặt. Mức theo tốc độ: đi -18 dB, chạy -12 dB, nước rút -8 dB. Tiếng tiếp đất từ tín hiệu có sẵn. Nguồn: bước chân tổng hợp thì yếu, đây là chỗ hợp nhất cho một gói nhỏ: Kenney "Impact Sounds" (CC0), cần bạn cho phép tải.
- **Game tham khảo:** The Last of Us và Metal Gear Solid 3 biến tiếng bước thành thước đo lén lút.
- **Tác động / Công sức:** 4 / S. Rủi ro: bước chân sai nhịp tệ hơn không có; chạy theo quãng đường, không theo đồng hồ. Độ chắc: cao rằng chưa có; thấp về nội dung chính xác của gói (reviewer nhớ lại, chưa kiểm).

#### Âm thanh 4. Hệ truy nã, màn hình thua và giao diện truyện đều câm

- **Hiện tại:** không có tham chiếu âm thanh trong: `scripts/wanted/WantedDirector.gd`, `scripts/ui/ViceHUD.gd`, `scripts/ui/ViceStars.gd`, `scripts/wanted/Officer.gd`, xe cảnh sát (có đèn hụ, không có còi; `scripts/roam/RoamTraffic.gd:123-124`), `scripts/wanted/BustedStamp.gd`, `scripts/story/StoryFail.gd`, `scripts/story/StoryChoice.gd`, `scripts/story/StoryPhone.gd`, `scripts/weapons/RadialWheel.gd`, `scripts/emotes/EmoteWheel.gd`, `scripts/story/StoryDayCard.gd`, `scripts/story/StoryEndSummary.gd`.
- **Vì sao đáng sửa:** đây là những khoảnh khắc người ta nhớ GTA và Yakuza. Một ngôi sao hiện ra không tiếng thì dễ bỏ lỡ.
- **Đề xuất (đều tổng hợp):** còi tuýt hai hồi từ vị trí bảo vệ khi lần đầu thấy người chơi; nốt lên cho mỗi sao được thêm, nốt xuống khi hết bị tìm; còi hụ lặp cho mỗi xe cảnh sát (nhiều nhất hai); tiếng dập dấu khi "BỊ TÓM!" và nhạc cắt cụt bằng `record_scratch`; `sad_trombone` trên thẻ thua; nền nhịp tim hoặc tích tắc khi một lựa chọn lớn đang mở; tiếng tick cho vòng chọn và điện thoại.
- **Game tham khảo:** tiếng chuông sao và radio cảnh sát của Vice City; nhạc hiệu chuyện phụ của Yakuza; âm thanh menu của Persona 5.
- **Tác động / Công sức:** 4 / S cho nhạc hiệu và UI, M nếu kèm còi hụ và còi tuýt đặt trong không gian. Rủi ro: còi tuýt có thể gây khó chịu, mỗi bảo vệ một lần mỗi lượt thấy, cách 6 giây. Độ chắc: cao về sự vắng mặt theo kết quả tìm kiếm, nhưng reviewer không đọc hết từng file, nên về nguyên tắc có thể có tiếng do nơi gọi khác phát.

#### Âm thanh 5. Thế giới mở không có tiếng nền, xe cộ im lặng

- **Hiện tại:** khi đi tự do người chơi nghe bài `roam_day` hoặc `roam_night` (`scripts/FreeRoam.gd:1136-1139`), xe của mình, và thứ mình bắn. `scripts/roam/RoamTraffic.gd` (20 tay ga, 3 ô tô, 2 buýt, `:22`), `Pedestrian.gd`, `PedestrianSpawner.gd`, `CrowdImpostors.gd`, `NightRoads.gd` không có âm thanh. Một lớp tiếng nền từng được đề xuất rồi gác ngày 2026-10-21 (`docs/superpowers/specs/2026-10-21-free-roam-design-proposal.md:259`).
- **Vì sao đáng sửa:** bản đồ là nơi có thật ở Thủ Đức, và một con phố Việt Nam nhận ra bằng tiếng trước khi bằng hình. Chỉ có một bài hát phủ lên thì thế giới như video ca nhạc.
- **Đề xuất:** node `RoamAmbience` hai lớp, cập nhật 4 lần mỗi giây. Lớp nền theo khu (BE6, hành lang đường, mall, campus, kênh) và giờ: ve, dế, tắc kè, chim, ếch tổng hợp được; tiếng phố ban ngày và tiếng đông người cần bản thu thật (Freesound lọc Creative Commons 0, hoặc gói Sonniss GDC Game Audio, giấy phép miễn phí bản quyền nhưng không phải CC0; cần bạn cho phép tải). Lớp điểm: bốn nguồn 3D bám bốn xe gần nhất (`RoamTraffic.vehicles_near`, `RoamTraffic.gd:710`), phát vòng máy theo tốc độ; xe bị chặn 2 giây thì bấm còi, nhiều nhất một tiếng mỗi 3 giây. Người đi đường không có giọng (luật không dùng giọng thật). Hạ cả lớp nền 10 dB trong cảnh phim và nhiệm vụ có nhạc riêng.
- **Game tham khảo:** Hồng Kông của Sleeping Dogs (nền theo quận cộng vài nguồn đặt vị trí); Vice City tắt radio khi rời xe để tiếng phố lên.
- **Tác động / Công sức:** 5 / M. Rủi ro: nền tổng hợp dở tệ hơn im lặng; xe tái sử dụng bị dịch chuyển tức thời nên phải đặt vị trí nguồn trước khi phát. Độ chắc: cao về sự vắng mặt; thấp về việc lớp tổng hợp nghe ra sao.

#### Âm thanh 6. Radio trên xe từ nhạc đã có, và nhạc đi theo trò nghịch

- **Hiện tại:** đi tự do đi bộ và ngồi xe dùng cùng một bài, ngồi xe to hơn 0,7 dB (`MusicDirector.gd:217`). Bị truy nã, đánh nhau khi đi tự do, vào quán: nhạc không đổi. Không có radio.
- **Vì sao đáng sửa:** bạn đã đặt khoảng 60 bài thật lên đĩa, mỗi bài nghe một lần trong nhiệm vụ của nó. Radio là nửa bản sắc của Vice City.
- **Đề xuất:** radio "mixtape" không cần tải gì mới: qua một nhiệm vụ thì bài của nó vào radio xe; các đài là danh sách ô nhạc gom theo tâm trạng ("Oldies", "Eurobeat", "Synth"); thư mục tùy chọn `user://music/radio/<đài>/`. Xuống xe: radio đục và nhỏ đi 2 giây như nghe từ xe đỗ rồi tắt, tiếng nền của phát hiện 5 lên thay. Nhạc theo trò nghịch: nối `GameFX.music_tension` với mức truy nã, chỉ dùng lọc và mức âm sẵn có. Ô nhạc tùy chọn `roam_wanted` từ hai sao. Hết trận thì nền hạ 6 dB trong đoạn quay chậm.
- **Game tham khảo:** radio của Vice City; tiếng piano của Untitled Goose Game chơi nhiều hơn khi ngỗng gây rối; Persona 5; Hotline Miami.
- **Tác động / Công sức:** 4 / M. Rủi ro: bài của nhiệm vụ mất bất ngờ nếu radio phát trước, nên chỉ mở sau nhiệm vụ; cần cân nhạc (phát hiện 2) trước. Độ chắc: cao về hành vi hiện tại. Bạn phải quyết định đi bộ tự do có giữ bài nhạc không. Bản game tham khảo đề xuất thêm một câu đùa "DJ" gõ chữ giữa các bài.

#### Âm thanh 7. Trò đùa âm thanh mang bản sắc Việt, đặt trong thế giới

- **Hiện tại:** phần hài bằng tiếng thì mạnh nhưng sống trong cảnh phim và vũ khí (nhạc hiệu meme, loa kẹo kéo với nhịp bolero ở `scripts/weapons/WeaponAudio.gd:151-180`, Siuuu). Đi dạo quanh BE6 thì không nghe được gì buồn cười.
- **Vì sao đáng sửa:** bạn muốn BE6 nhiều trò nghịch; trò đùa âm thanh đặt trong thế giới thì rẻ, không cần mô hình mới, và mỗi cái là một thứ để chọc vào.
- **Đề xuất:** karaoke ở bàn nhậu sân BE6 ban đêm (đá cái loa: `record_scratch`, đám đông "ồ", `sad_trombone`, hàng xóm rượt); loa rao của xe hàng rong nói "tiếng Việt giả" đúng thanh điệu (`DialogueVoice` đã biến câu thành đường cao độ); trống trường ba hồi một hồi dài lúc đổi tiết; tắc kè, gà gáy, chó sủa đáp lại còi xe; chuông điện thoại của bảo vệ trong màn lén làm lộ vị trí; radio hàng xóm từ file tùy chọn `user://sfx/neighbor_radio`.
- **Game tham khảo:** âm thanh đường phố kéo vào chuyện phụ của Yakuza; karaoke của Sleeping Dogs; chiếc radio trong Untitled Goose Game.
- **Tác động / Công sức:** 4 / M (mỗi cái S khi đã có nguồn phát và bộ lọc loa). Rủi ro: phình phạm vi; làm loa karaoke và xe hàng rong trước. Độ chắc: trung bình. Hai điểm cần bạn phán: nhạc hiệu xe kem tổng hợp thì gần với "nhạc bằng code"; và đoạn bolero tổng hợp của loa kẹo kéo là mẩu nhạc bằng code cuối cùng còn trong game (`docs/PHASE_E_OWNER_KIT.md:416`).

#### Âm thanh 8. Cấu trúc trộn: một đường hạ nhạc, một bus giọng nói, tiếng vang, xử lý quay chậm

- **Hiện tại:** các bus (kênh trộn) tạo lúc chạy: Master có bộ hạn mức cứng, Music, SFX, UI (`scripts/GameFX.gd:118-133`), thêm `MusicBed` (`MusicDirector.gd:228-239`) và `Sting` (`scripts/horror/ScareDirector.gd:233-242`). Nhạc nằm trên hai bus khác nhau, nên bộ lọc khi chậm thời gian không với tới nhạc cảnh phim và nhạc đêm (`CinePlayer.gd:189`, `NightMusic.gd:53`). Ba hệ hạ nhạc theo ba cách; `RandomScares` và `ScareDirector` đổi thẳng âm lượng bus Music của người dùng rồi trả giá trị đã lưu (`scripts/roam/RandomScares.gd:292-315`, `ScareDirector.gd:490-498`), nên kéo thanh Nhạc đúng lúc đó là bị ghi đè. Không gì hạ nhạc dưới giọng nói. Không có tiếng vang ở đâu. Bốn nguồn phát để lạc trên Master, ngoài thanh Hiệu ứng (`scripts/HUDManager.gd:274-293`, `scripts/StageExtra_EOSExam.gd:230-235`). Một đòn kết thúc bắn tới năm lớp tiếng chồng nhau (`Impact.gd:54-56`), vụ nổ phát ở +6 dB (`WeaponDirector.gd:712`).
- **Vì sao đáng sửa:** từng phần chạy tốt riêng lẻ; cộng lại chúng sẽ giành nhau ngay khi thêm tiếng nền, radio và nhiều giọng hơn.
- **Đề xuất:** đưa mọi nguồn nhạc về `MusicBed`; thay ba đường hạ nhạc bằng một (`duck_request(owner, db, fade)`, yêu cầu sâu nhất thắng); bus `Voice` và bộ nén trên `MusicBed` để nhạc tự lùi 4-6 dB dưới lời thoại; bus `World` có hạn mức riêng, bộ lọc 1,2 kHz khi chậm thời gian và vang nhẹ bật theo từng cảnh trong nhà; làm đục tiếng khi menu tạm dừng mở; dời bốn nguồn lạc về SFX.
- **Game tham khảo:** Persona 5 hạ nhạc dưới mọi câu có lồng tiếng; bullet time của Max Payne hạ mọi thứ một quãng tám trừ nhịp tim; nội thất của Yakuza có vang phòng ngắn.
- **Tác động / Công sức:** 3 / M (S cho phần định tuyến, đục tiếng khi tạm dừng và bốn nguồn lạc). Rủi ro: `tests/test_music.gd` và test kinh dị khẳng định hành vi hạ nhạc và tên bus hiện tại. Độ chắc: cao về cấu trúc; chưa kiểm bộ hạn mức hôm nay có "bơm" nghe được không.

#### Âm thanh 9. Chất lượng tổng hợp: vỡ tiếng, 22 kHz, tiếng vút, đuôi tiếng súng, tiếng bíp UI

- **Hiện tại:** các điểm có lẽ yếu, suy từ công thức: cắt cứng nằm sẵn trong các tiếng to (biên độ các lớp cộng tới 2,8 cho `explosion`, 1,9 cho `shot_shotgun`; `scripts/cine/CineAudio.gd:148`, `WeaponAudio.gd:96`, `:107`, `scripts/combat/ImpactAudio.gd:157`); mọi thứ là mono 22,05 kHz (`CineAudio.gd:16`); tiếng vút là nhiễu tắt dần từ mức đầy, tức "tss" (`WeaponAudio.gd:83`, `:110`); tiếng súng là một chùm nhiễu và một sin tụt 0,18 giây (`WeaponAudio.gd:94`); tiếng UI là sin trần (`GameFX.gd:813-852`); vòng máy xe đi kèm dài 0,5 giây, tần số gốc 28 Hz mà loa laptop không phát được (`generate_audio.py:26-46`). Các file thay thế của riêng bạn che vài điểm này, nhưng chỉ trên máy bạn.
- **Vì sao đáng sửa:** đây là các tiếng phát nhiều nhất.
- **Đề xuất:** cắt mềm trong `_to_wav` (một thay đổi cải thiện mọi tiếng to); cho một tiếng xin 44,1 kHz; công thức tiếng vút mới; tiếng súng ba lớp (tiếng nổ 3 ms, thân, đuôi có hai tiếng dội khi ở ngoài trời); thêm họa âm cho `tick` và `pop`, hoặc thay bằng Kenney "Interface Sounds" hay "UI Audio" (CC0, cần bạn cho phép tải); vòng máy dài 2 giây có họa âm cao.
- **Game tham khảo:** bản gốc không nêu.
- **Tác động / Công sức:** 3 / M (riêng cắt mềm là S). Độ chắc: trung bình; đây là phát hiện cần tai người nhất.

#### Âm thanh: mục nhỏ

- Phát hiện 10, bộ nhạc mặc định miễn phí nằm dưới nhạc của bạn (tác động 2 hôm nay, 5 nếu chia sẻ bản dựng; công sức M): nhạc đọc từ `user://music/<slot>` rồi im lặng (`CineAudio.gd:39-46`), nên bản đưa cho người khác không có nhạc. Đề xuất thêm một bậc dự phòng `res://assets/music_default/<loại>` với khoảng 12 bài theo loại. Nguồn cần bạn duyệt và kiểm giấy phép từng trang: Musopen (bản thu phạm vi công cộng của nhạc cổ điển, hợp chất "nhạc xưa mỉa mai"), Kevin MacLeod (CC BY 4.0, phải ghi công; dự án đã dùng "Sneaky Snitch"), FreePD và HoliznaCC0 (CC0), Kenney "Music Jingles" (CC0). Điều khoản từng nguồn là reviewer nhớ lại, cần kiểm khi tải. Ghi chú: thư mục người dùng giữ cùng một bài hai lần cho 64 ô (`.mp3` và `.ogg`, tổng 806 MB); chỉ tốn đĩa, không phải lỗi.

### 4.7 Các màn học: Màn 1-6, Extra, KHÁM PHÁ CAMPUS (`stages.md`)

Bốn ý chính của reviewer:

1. Cốt truyện đã dựng lại ý hay nhất của năm trên bảy màn, tốt hơn một thế hệ. Ngày 0 là Màn 1 và Extra; màn nằm vùng căn tin Ngày 4 là luật giữ khay của Màn 5 có mục đích (`scripts/story/missions/MissionCanteen.gd:2`); Ngày 5 và 7 là bộ máy gõ phím của Màn 6 có lính xông vào giữa các đợt (`scripts/story/StoryHack.gd:1-16`); đòn cuối Ngày 7 là "Đòn chân kẹp cổ số 21" của Màn 4 (`scripts/story/missions/MissionBossSaber.gd:6,21`). Người chơi xong truyện rồi mở KHÁM PHÁ CAMPUS sẽ gặp bản cũ và phẳng hơn của thứ đã chơi.
2. Trong 12 thay đổi của bản review 2026-10-20: 3 đã làm (sát nút sớm và chuỗi nhân hiện to ở Màn 1; cửa hàng dùng bàn phím ở Màn 5; thẻ chuyển cảnh 3 giây), 1 làm một phần (Màn 4 có trống mỗi nhịp), 8 chưa làm.
3. Các màn học chỉ nối với phần còn lại qua một luật ẩn: Kết F cần hạng S ở Màn 3, Màn 6 và Extra (`scripts/story/StoryDirector.gd:392-397,407`).
4. Khuyến nghị: thôi coi chúng là một chế độ riêng; biến thành lớp học kiểu Bully trong thế giới truyện; sửa trước ba màn mà truyện dùng hoặc Kết F cần (Extra, Màn 1, Màn 3); bỏ phần giành chỗ đỗ của Màn 2.

Hệ thống chung của truyện đã tới các màn học chưa: chỉ Màn 1 có Chế độ Dễ, có chỉnh bằng bot "vụng" và có cắt cảnh xem trước; không màn nào dùng công thức "đòn trúng", `FxPool`, look riêng hay thẻ hạng kiểu truyện. Thứ tự "cũ" nhất trước: Màn 3, Màn 2 (nửa bãi xe), Màn 5, Màn 4, Extra, Màn 6, Màn 1.

#### Màn học F1. Hiện luật Kết F, và cho biết hạng S cần gì

- **Hiện tại:** Kết F đòi S ở Màn 3, 6 và Extra (`StoryDirector.gd:392-397`). Chỗ duy nhất ghi điều này là hướng dẫn chơi (`docs/HUONG_DAN_CHOI.md:164-165`), và cũng chỉ nói "chơi các màn học thật tốt". Không màn nào hiện ngưỡng S: đoạn kết quả in điểm, không in đích (`scripts/Stage3_ClassroomFAP.gd:863,868-874`; `scripts/Stage6_CapstoneBoss.gd:953`; `scripts/StageExtra_EOSExam.gd:919-921`). Nhãn điểm vào chỉ có tên và [E] (`scripts/FreeRoam.gd:817-832`).
- **Vì sao đáng sửa:** kết đẹp nhất bị khóa sau một luật người chơi không thể tự phát hiện trong game, ở một chế độ họ không có lý do mở.
- **Đề xuất:** (1) tab điện thoại "Bảng điểm" (`scripts/story/StoryPhone.gd`, `TABS` ở dòng 17): ba dòng "Roll call FAP", "Capstone 23:59", "Coi thi EOS" kèm hạng tốt nhất và dòng "Cần hạng S ở cả ba để nhận học bổng". (2) Bảng tổng kết: ở Kết A thêm khối "HỌC BỔNG: thiếu hạng S ở ..." (3) Mỗi thẻ kết quả màn học: "Hạng S từ N điểm" và hai nguồn điểm lớn nhất; nhãn điểm vào thêm hạng tốt nhất. (4) Hướng dẫn chơi nêu tên ba màn.
- **Game tham khảo:** Persona 5 hiện kết quả thi thành bảng xếp hạng và nói chỉ số nào một lựa chọn bị khóa đang cần; Hades để nhân vật nói ra điều kiện kết.
- **Tác động / Công sức:** 4 / S. Rủi ro thấp, chỉ là chữ. Độ chắc: cao.

#### Màn học F2. Gộp màn học vào thế giới truyện thành lớp học năm cấp có phần thưởng

- **Hiện tại:** một mục menu riêng, một danh sách chọn màn (`scripts/StageManager.gd:914-1034`), không tiến triển, xu không có chỗ tiêu, kết đẹp nhất giấu sau chúng.
- **Vì sao đáng sửa:** cho thế giới mở một lý do ghé trường mỗi ngày, cho màn học lý do tồn tại, và thay "S ở ba trò chơi nhỏ cũ" bằng thứ người chơi lớn dần trong bảy ngày.
- **Đề xuất:** (1) Một loại cột mới "LỚP HỌC" trong `StorySideActivities`, từ Ngày 1; hai lớp "ngồi bàn" làm được ở nhà: cạnh "đi ngủ" ở giường BE6 thêm "[E] Làm đồ án" (Màn 6, ban đêm). (2) Một dòng thời khóa biểu trên thẻ ngày và tab "Nhiệm vụ": mỗi ngày một hai lớp "mở", đặt vào các ngày truyện vốn ghé trường (Ngày 1 và 4); tùy chọn, không bao giờ chặn truyện. (3) Mỗi lớp cấp 1-5, lưu như `SideRecords`; một cấp dài 60-90 giây. (4) Phần thưởng nhỏ, cụ thể: lớp Vovinam mỗi cấp một nâng cấp cận chiến, cấp 5 là "Đòn 21" làm động tác hạ kẻ cuối; Capstone: chuỗi gõ chịu được một lỗi trong `StoryHack`; căn tin: đồ ăn tăng máu tối đa trong ngày; coi thi: ảnh màn rình ổn định nhanh hơn; đua xe: bình nitro lớn hơn; điểm danh: thưởng Cóc Vàng "chuyên cần". (5) Kết F đổi từ "S ở màn 3, 6, 7" sang "cấp 3 trở lên ở mọi lớp" (hoặc GPA 3,6 hiện trong "Bảng điểm"). (6) KHÁM PHÁ CAMPUS ở lại làm sân tập mở mọi cấp.
- **Game tham khảo:** Bully (mỗi lớp năm cấp, khoảng hai phút, xuất hiện trên đồng hồ trường hai lần mỗi ngày, mỗi lần qua mở một lợi thế cụ thể: Gym cho đòn mới, Chemistry cho pháo và bom thối, Shop cho xe đạp tốt hơn); Persona 5 (trả lời trong lớp và học ở bàn ban đêm tăng Knowledge).
- **Tác động / Công sức:** 5 / L (khung là M; bảng cấp của từng màn đi kèm F4-F9). Rủi ro: phạm vi; phần thưởng đụng các số cận chiến đã cân; ngưỡng 3 ms không bị đe dọa vì màn học là cảnh riêng. Độ chắc: trung bình; reviewer không kiểm được bạn muốn thêm bao nhiêu nội dung tùy chọn trong các ngày truyện.

#### Màn học F3. Extra: sửa phím [S], thêm Chế độ Dễ, cho cú bắt quả tang có lực, rồi các "ca thi" kiểu Papers, Please

- **Hiện tại:** [S] vừa đi lùi vừa chụp ảnh (`StageExtra_EOSExam.gd:550-552,625-626`); ảnh phí ghi "tốn 1 ảnh" (`:819-820`). Không có `Difficulty.pick` trong file dù đây là cảnh truyện `d0_exam` (`scripts/story/StoryMissions.gd:86`). Bắt đúng chỉ là một bảng nổi, một tiếng và học sinh thu nhỏ lại (`:864-885`). Dấu hiệu gian lận kéo dài 0,85-1,5 giây (`:40-45`) và không gì chỉ cho người mới cần nhìn gì.
- **Vì sao đáng sửa:** đây là việc thứ hai người mới làm trong truyện. Một phím ăn mất bằng chứng và một cú bắt không có lực tạo ấn tượng đầu sai.
- **Đề xuất:** đợt rẻ, làm ngay: (1) chụp ảnh theo phím của truyện ([Q] hoặc chuột phải giơ máy, [E] hoặc chuột trái chụp), [S] chỉ đi. (2) Dễ: dấu hiệu dài hơn 30 %, 10 ảnh, dấu hiệu đầu tiên mỗi loại được viền. (3) Lần bắt đầu tiên mỗi loại hiện thẻ 1,5 giây "THỦ ĐOẠN: Alt+Tab". (4) Bắt đúng: camera đẩy vào 0,6 giây qua `CameraDirector`, chậm thời gian ngắn, đầu học sinh gục xuống bàn, tiếng đóng dấu; bắt sai: cả phòng quay lại nhìn. Đợt làm lại (cùng F2): năm "ca thi", mỗi ca thêm một luật trên tờ quy định; bắt bằng cách đối chiếu hai chi tiết.
- **Game tham khảo:** Papers, Please (mỗi ngày thêm một luật, bắt người bằng hai chi tiết mâu thuẫn); Hitman (mục tiêu ngừng hành vi đáng ngờ khi bị đứng nhìn).
- **Tác động / Công sức:** 4 / S cho đợt rẻ, M cho các ca. Rủi ro: bộ ghi phát lại của truyện và nhịp "kính lóe" dùng chung cảnh này (`:154-282`), giữ nguyên thời điểm. Độ chắc: cao về xung đột phím và thiếu Dễ; trung bình về tần suất ảnh phí.

#### Màn học F4. Màn 1: thử lại theo checkpoint và dùng xe thật

- **Hiện tại:** một lượt 294 giây, thua là chạy lại từ đầu (`scripts/HUDManager.gd:584-585`), chỉnh sao cho bot vụng qua khoảng nửa số lượt (`scripts/RoadEvents.gd:22-24`). Xe bị chặn ở 81 km/h, không nitro (`scripts/PlayerBike.gd:11,43`), trong khi xe đi tự do và phần còn lại của truyện chạy 120 km/h có nitro. Cụm sát nút thưa dần: sau 620 m thì các cụm kế ở 1750, 2050, 3100, 3500 m (`scripts/TrafficSpawner.gd:22`).
- **Vì sao đáng sửa:** là màn mở truyện, người mới ở Thường nên tính tới việc lặp năm phút cùng một con đường một hai lần trước khi game cho thấy thứ gì khác.
- **Đề xuất:** (1) ba chặng, chia đồng hồ ở hai cổng checkpoint có sẵn (`RoadEvents._build_checkpoints`, `:516-560`); hết giờ thì chạy lại chặng hiện tại. (2) Chuyển màn sang `OWNER_PROFILE` có nitro và chỉnh lại ngân sách giờ (reviewer chọn cách này), hoặc giữ tốc độ và cắt còn 3 km hay nhất. (3) Thêm hai cụm ngược chiều giữa 700 và 1700 m, hai cụm sau 3500 m. (4) 120 m đầu không tính giờ, có xe buýt đỗ để núp gió và một khúc drift có sơn chỉ dẫn.
- **Game tham khảo:** Burning Route của Burnout 3 (2-3 phút, chạy lại tức thì); Forza Horizon (tua lại hoặc checkpoint).
- **Tác động / Công sức:** 4 / M. Rủi ro: phải chỉnh lại nhịp Ngày 0; xe nhanh hơn làm tăng tải dựng dọc 5,5 km, cần kiểm ngưỡng hiệu năng. Độ chắc: trung bình.

#### Màn học F5. Màn 3: làm lại thành lớp học kiểu WarioWare

- **Hiện tại:** pha 1 có một đáp án áp đảo: bấm Tab rồi chờ 5 giây là có mã rõ (`Stage3_ClassroomFAP.gd:519-529`), nên chỉ khoảng 8 trên 45 giây có ý nghĩa. Pha 2 là 75 lần bấm Space theo nhịp 0,8 giây với cửa sổ 0,12 giây, dưới bốn thanh đo (`:600-697`, `:47-48`). Câu đố là kiến thức IT gõ bằng tiếng Anh ("encapsulation", "o(log n)": `:50-61`), người không học IT trượt vì kiến thức. Công thức hạng còn lặng lẽ thưởng 40 điểm mỗi ly cà phê không dùng (`:861`).
- **Vì sao đáng sửa:** màn người chơi phải giỏi để được kết đẹp nhất lại là màn kém vui nhất khi lặp.
- **Đề xuất:** một màn hình, mỗi lúc một động từ. Một lượt là 12 yêu cầu nhỏ 3-4 giây, nhanh dần mỗi bốn yêu cầu, ba "mạng" là sự kiên nhẫn của cô giáo: "NHẬP MÃ!", "GIẤU ĐIỆN THOẠI!", "GẬT ĐẦU!", "ĂN LẸ!", "TRẢ LỜI!" (chọn 1 trong 3, đùa về đời sống trường thay cho kiến thức IT), "CHUYỀN MÃ!". Mỗi lần hỏng diễn ra trong 3D: cô đi gần thêm một bàn. Mã điểm danh thành yêu cầu "trùm" cuối (ba ký tự trên máy chiếu, ba trong tin nhắn của bạn có mồi nhử). Bỏ buồn ngủ, đói và điểm thưởng cà phê.
- **Game tham khảo:** WarioWare (một động từ, 3-5 giây, bốn mạng, nhanh dần, có trò trùm); câu hỏi trong lớp của Persona 5 là trắc nghiệm.
- **Tác động / Công sức:** 4 / M (viết lại `tests/test_stage3_classroom.gd`). Độ chắc: cao về chẩn đoán, trung bình về danh sách yêu cầu.

#### Màn học F6. Màn 4: thành võ đường dạy đúng hệ đánh thật

- **Hiện tại:** một làn nhịp 30 nốt (ba hiệp 8, 10, 12 nốt ở 85, 110, 135 BPM) và một đòn kết thúc năm bước thuộc lòng, trượt là về bước 1 và mất 3 giây (`scripts/Stage4_Vovinam.gd:741-781`, `:866-881`). Không liên quan tới `scripts/combat/`; các trận Vovinam đường phố thật thì có riêng (`scripts/story/SideVovinam.gd:1-10`).
- **Vì sao đáng sửa:** game có hai thứ cùng tên Vovinam; cái nằm ở ô "lớp học" là cái không dạy gì người chơi dùng.
- **Đề xuất:** giữ cảnh (sân, thầy trên bục, tám bạn tập), thay làn nhịp. Thầy hô và làm mẫu một đòn trên hình nộm trong một ô nhịp ("Đấm ba đòn!", "Đá tạt!", "Đỡ rồi phản!", "Lăn né!", "Quật!"); trò đáp bằng phím thật trên `PlayerCombat` thật với một bạn tập mặc giáp. Trống (`Stage4_Vovinam.gd:483-490`) ở lại làm đồng hồ ô nhịp. Năm cấp; cấp 1 kiêm bài dạy đánh trước trận đầu Ngày 1. Đòn 21 thành chuỗi đọc dấu hiệu, mỗi dấu hiệu một lần thử lại.
- **Game tham khảo:** lớp Gym của Bully; Rhythm Heaven (ô nhịp hỏi đáp); Punch-Out!! (đọc dấu hiệu); phòng tập của Sifu.
- **Tác động / Công sức:** 4 / M đến L. Rủi ro: hệ cận chiến dựng quanh người chơi của FreeRoam; các hang ổ đã chứa một `PlayerCombat` ngoài FreeRoam (`scripts/story/StoryBasement.gd:159`, `scripts/story/StoryTower.gd:176`) nên một cảnh màn học có lẽ cũng được. Độ chắc: trung bình.

#### Màn học F7. Màn 5: khay công bằng, bảng đơn, cửa hàng là chỗ tiêu đầu tiên của ví

- **Hiện tại:** khay nghiêng ngẫu nhiên theo đồng hồ (`scripts/Stage5_Canteen.gd:781-789`), người đi lại đổi hướng không báo trước (`:753-771`), hai đơn nối tiếp (`:50-53`), ngân sách ngẫu nhiên không nối với ví (`:830`).
- **Vì sao đáng sửa:** "tôi đổ khay vì game tung xúc xắc" là kiểu thua mà mốc chất lượng loại bỏ.
- **Đề xuất:** độ nghiêng chỉ đến từ tốc độ của người chơi và va chạm; người sắp rẽ quay đầu 0,4 giây và có dấu nhỏ; bảng ba đơn cùng lúc, mỗi đơn một đồng hồ, có thưởng khi giao liền không đổ; cửa hàng tiêu Cóc Vàng từ `StageManager.wallet` (`spend()` ở `:294-300`) và đồ mua được giữ lại (đồ ăn tăng máu tối đa trong ngày truyện, Monster nạp nitro).
- **Game tham khảo:** Overcooked (thanh đơn có đồng hồ riêng, hệ số thưởng); Diner Dash; Crossy Road; quán ăn của Yakuza.
- **Tác động / Công sức:** 3 / M. Rủi ro: giữ đồ nghĩa là thêm vào định dạng lưu (`progress.cfg` `[roam]`). Độ chắc: cao về độ nghiêng không công bằng; trung bình về hiệu ứng đồ ăn (phụ thuộc F2).

#### Màn học F8. Màn 6: giữ, thêm lựa chọn (màn tốt nhất của bộ cũ)

- **Hiện tại:** vòng chơi chặt với một chiến lược, không có Dễ. Ba kho từ trơn (`scripts/Stage6_CapstoneBoss.gd:43-45`), các đợt chỉ khác khoảng sinh và thời gian rơi (`:557-562`).
- **Vì sao đáng sửa:** (bản gốc) thiếu mọi quyết định ngoài "gõ nhanh hơn", thiếu Chế độ Dễ, thiếu lý do quay lại.
- **Đề xuất:** ở giây 30 và 60 dừng 2 giây với ba thẻ, chọn bằng 1 / 2 / 3 ("Code review: làn của bạn rơi chậm 20 %", "Pair programming", "Caffeine", "Deadline extension: +5 s"); đợt 3 có 30 % "đạn" là từ có ký hiệu (`null->ptr`, `i:=0`, `git rebase -i`) gây gấp đôi; `Difficulty.pick` cho khoảng sinh và thời gian rơi như `MissionHack.gd:139-140`; đặt thẻ và dạng từ vào `TypingCore` để `StoryHack` dùng chung.
- **Game tham khảo:** The Typing of the Dead; Vampire Survivors (chọn 1 trong 3 ở mỗi mốc); Epistory.
- **Tác động / Công sức:** 3 / M (riêng Dễ và dạng từ là S). Rủi ro: phím ký hiệu phụ thuộc bố cục bàn phím. Độ chắc: cao.

#### Màn học F11. Một vỏ chung cho các màn: thẻ hạng có tiêu chí, Chế độ Dễ, công thức "đòn trúng"

- **Hiện tại:** bảy bản sao của cùng đoạn code bảng kết quả, không có lớp độ khó hay cảm giác dùng chung.
- **Vì sao đáng sửa:** (bản gốc dẫn Yakuza) cùng một thẻ kết quả là thứ làm bốn mươi trò chơi rời thành một hệ thống.
- **Đề xuất:** một `StageShell` nhỏ mọi màn gọi: `StoryRankCard` của truyện thay cho đoạn văn; `Difficulty.pick` đọc một lần mỗi màn; các mức `Impact` cho vài cú đánh có sẵn. Làm cùng với màn nào trong F3-F8 đi trước.
- **Game tham khảo:** Yakuza trình bày mọi kết quả trò chơi nhỏ trên cùng một thẻ.
- **Tác động / Công sức:** 3 / M. Rủi ro: `StageManager._result_card_box` tìm đường dẫn node cố định (`:862-878`); test đọc `modal_title`. Độ chắc: cao.

#### Màn học: mục nhỏ

- F9, Màn 2 (tác động 2; bỏ là S, sự kiện cho đoạn chạy là M): đối thủ giành chỗ đỗ là một xe tốc độ cố định 4,6 (`scripts/Stage2_Parking.gd:57`, `:742`), đoạn chạy là 24 chướng ngại cách đều (`:910-937`). Trong thế giới mở người chơi đỗ ở đâu cũng được bằng [F], nên "đua giành chỗ" không dạy gì dùng được. Đề xuất: bỏ pha 1 khỏi vai trò màn chơi, giữ hai nhịp hay (quẹt thẻ ở thanh chắn, máy bán hàng) làm khoảnh khắc thế giới mở; giữ đoạn chạy làm sự kiện "trễ học" 40 giây. Độ chắc: trung bình; reviewer ghi rõ bạn có thể còn gắn bó với màn giành chỗ.
- F10, dọn luật trong giao diện màn học (tác động 2 nhưng là tuân thủ luật; S): emoji ở nhãn cửa hàng và hình kéo thả (`Stage5_Canteen.gd:58-65`, hiện ở `:116,870`), dấu chéo và dấu tích ở `:941,951`, dấu chéo trên nút đóng của bảng chọn màn (`StageManager.gd:956`); mũi tên kiểu emoji làm biểu tượng phím (`Stage4_Vovinam.gd:59-63,171`) trong khi phần còn lại viết `[←]`. Tên thương hiệu thật trong chữ: 7-Eleven, Monster Energy, Sting, Indomie (`Stage5_Canteen.gd:58-62`), Viettel (`Stage3_ClassroomFAP.gd:295,482`), Apple Watch (`StageExtra_EOSExam.gd:44`), Passio (`StageManager.gd:626`); `assets/textures/seven_eleven_sign.png` vẽ bằng code nhưng dùng tên và sọc màu của chuỗi thật. Phần emoji đã vào Gói 0; phần tên thương hiệu là quyết định của bạn (mục 7).

### 4.8 Kỹ thuật: hiệu năng, độ bền, sẵn sàng phát hành (`tech.md`)

Số liệu reviewer đo cho bản này: máy bạn là Ryzen 5 7640HS, 16 GB RAM, RTX 4050 Laptop, màn 1920x1200 ở **144 Hz**; bạn đang để chất lượng CAO, toàn màn hình, kiểu Vice; thế giới dựng mất khoảng 3,0 giây khi chạy không cửa sổ, chưa tính đám đông, xe, vũ khí và lớp truyện; lần đo khung hình gần nhất là lúc chạy pin (sảnh BE6 69, cổng trường 61, menu chính 41-45; `PLAN.md:302-316`); bản Windows gần nhất dựng ngày 2026-10-20.

**Đính chính so với bản brief:** brief ghi game "chưa push, chưa phát hành". Bản kỹ thuật kiểm thấy `origin/main` đã được push đầy đủ ngày 2026-11-10, tag `v1.0.0` (2026-10-20) có trên remote, và `.github/workflows/release.yml:6-8` tự phát hành cho mọi tag `v*`. Bản này dùng số liệu của bản kỹ thuật.

#### Kỹ thuật T1. Menu đồ họa thiếu mọi cài đặt máy yếu cần; mức thấp nhất tắt rất ít

- **Hiện tại:** ở kiểu Vice, ba mức chỉ đổi MSAA và bóng mặt trời (`scripts/GameFX.gd:417-435`; `scripts/ViceStyle.gd:457-458`, `:121`; `scripts/LookPresets.gd:227-229`; `scripts/fx/FxPool.gd:218`). Không bao giờ hạ ở mức nào: chất lượng lọc bóng mềm (`project.godot:42,44`), atlas bóng đèn điểm 8192 (`project.godot:43`), lọc dị hướng 8x, tỏa sáng, số người (`scripts/roam/PedestrianSpawner.gd:35-36`), số xe, khoảng cách vẽ nhà (`scripts/MapBuilder.gd:106-107`). Không có: tỉ lệ dựng hình hay FSR, chọn V-Sync, giới hạn khung hình, chọn mức lần chạy đầu (mặc định mức 2, `GameFX.gd:63`).
- **Vì sao đáng sửa:** chi phí GPU chính của kiểu hình này là số điểm ảnh phải tô, và cần gạt duy nhất co được nó (tỉ lệ dựng hình) lại thiếu. Một người bạn dùng đồ họa tích hợp sẽ bắt đầu ở mức 2, độ phân giải gốc. Menu của chính bạn chạy 41-45 khung hình khi dùng pin (`PLAN.md:308`).
- **Đề xuất:** (1) "Độ phân giải 3D" 50 / 67 / 77 / 100 % với FSR 1.0 dưới 100 %. (2) Buộc các công tắc engine còn thiếu vào mức chất lượng (bóng mềm, atlas bóng đèn điểm 2048 ở mức 0, tắt tỏa sáng ở mức 0 trên GPU tích hợp). (3) "Mật độ người và xe" 50 / 75 / 100 %. (4) "Giới hạn khung hình" 60 / 144 / không và "V-Sync". (5) Lần chạy đầu: chọn theo `RenderingServer.get_video_adapter_type()`.
- **Game tham khảo:** Fortnite và Overwatch 2 (thanh tỉ lệ dựng hình tách khỏi độ phân giải UI, tự dò lần đầu); GTA V (thanh mật độ dân cư).
- **Tác động / Công sức:** 4 (5 trên máy yếu của bạn bè, 2 trên RTX của bạn) / S cho mục 1, 2, 4; M nếu kèm 3 và 5. Rủi ro: FSR 1.0 làm mềm nét pastel dưới 67 %. Độ chắc: cao về việc các mức làm gì; trung bình về chỗ thời gian khung hình đi đâu (chưa đo trên GPU).

#### Kỹ thuật T2. Màn 144 Hz, game di chuyển mọi thứ ở 60 Hz không nội suy

- **Hiện tại:** người chơi, xe, người đi đường và xe cộ di chuyển trong `_physics_process` (`scripts/ThirdPersonController.gd:316`, `scripts/PlayerBike.gd:1214`, `scripts/roam/Pedestrian.gd:215`, `scripts/roam/RoamTraffic.gd:353`). Camera cập nhật mỗi khung hình (`ThirdPersonController.gd:753-767`, `scripts/camera/CameraDirector.gd:184`). Nội suy vật lý tắt, V-Sync mặc định bật, không có giới hạn khung hình.
- **Vì sao đáng sửa:** ở 144 khung hình, thân chỉ đổi vị trí ở 60 trên mỗi 144 khung, theo nhịp không đều 2-3-2-3. Camera bám một đích nhảy bậc nên thế giới rung giật khi chạy và rẽ dù bộ đếm FPS cao. Nó đọc thành "không mượt" và có lẽ là một phần lời chê "cảm giác" của bạn về camera và lái xe.
- **Đề xuất:** (1) nhỏ và an toàn: cài đặt giới hạn khung hình, mặc định 60 (`Engine.max_fps = 60`); cũng giảm nóng và tiếng quạt. (2) Sửa thật, thử trên một nhánh: `physics/common/physics_interpolation=true`, cần `reset_physics_interpolation()` sau mọi lần dịch chuyển tức thời và camera đọc `get_global_transform_interpolated()`. Chấm bằng mắt ở 144 Hz trên xe rồi giữ hoặc bỏ.
- **Game tham khảo:** Rocket League (vật lý 120 Hz cố định, vẽ có nội suy).
- **Tác động / Công sức:** 4 trên máy bạn / S cho giới hạn, M cho nội suy. Rủi ro: nội suy thêm một bước vật lý độ trễ hình và để vệt sau lần dịch chuyển nào sót reset. Độ chắc: cao rằng cấu hình đúng như tả; trung bình về việc bạn thấy nó mạnh cỡ nào (cần một lần nhìn, ảnh chụp không giúp được).

#### Kỹ thuật T3. Vào đi tự do làm game đứng vài giây, khoảng 10-15 lần mỗi lượt truyện, không có màn hình tải

- **Hiện tại:** `StageManager.go_to_roam()` gọi thẳng `change_scene_to_file`, theo thiết kế "không thẻ chuyển cảnh" (`scripts/StageManager.gd:201-216`); truyện dùng nó cho mọi lần về thế giới mở (`scripts/story/StoryDirector.gd:495-496`), hang ổ và tòa nhà đêm cũng vào kiểu chặn (`StoryDirector.gd:499-505`). `FreeRoam._ready` dựng mọi thứ trên luồng chính (`scripts/FreeRoam.gd:181-234`). Không gì sống sót giữa các lần ghé: truyện có 16 cảnh hang ổ, 2 cảnh màn học và một cảnh kinh dị, nên một lượt chơi dựng lại cùng thế giới khoảng 10-15 lần. Texture được giải mã từ PNG thô lúc chạy (`scripts/CharacterBuilder.gd:1789-1800`, `scripts/FPTUCampusBuilder.gd:128-137`): 157 file, 37,8 triệu điểm ảnh, mỗi phiên một lần.
- **Vì sao đáng sửa:** màn hình dừng ở khung cuối 4-8 giây không phản hồi; trên máy chậm hơn trông như treo.
- **Đề xuất:** (1) S: thẻ tải toàn màn hình trên lớp của StageManager (lớp chuyển cảnh đã có, `StageManager.gd:679-689`), kèm một mẹo hoặc mục tiêu hiện tại; dùng cùng thẻ cho hang ổ. (2) M: không dựng lại, giữ node FreeRoam sống khi hang ổ hay màn học chạy rồi gắn lại. (3) M-L, chỉ khi bỏ (2): chia `_ready` qua nhiều khung hình hoặc dựng vùng trên luồng phụ. (4) S: tải texture qua bản đã nhập `.ctex`.
- **Game tham khảo:** thẻ "Welcome to ..." khi qua đảo của Vice City; thẻ mẹo mỗi lần tải khu của Yakuza 0.
- **Tác động / Công sức:** 4 / S cho thẻ, M cho giữ thế giới sống. Rủi ro: thế giới giữ sống mang trạng thái (truy nã, đám đông, giờ) mà hôm nay được xóa nhờ dựng lại; cần danh sách reset rõ. Độ chắc: cao về tải chặn và thiếu thẻ; thời gian tải khi có cửa sổ thì chưa đo.

#### Kỹ thuật T4. Không gì đo phần vẽ hình: thêm bảng thời gian khung hình, nhật ký giật, chuyến chạy đo

- **Hiện tại:** cổng duy nhất là thời gian script vật lý dưới 3 ms khi chạy không cửa sổ (chín `test_*_perf.gd`, `docs/qa/FLAKY_TESTS.md:59-71`), không gồm phần vẽ. Game chỉ hiện FPS trung bình khi đi tự do (`FreeRoam.gd:1351`). Bảng số khi cắm sạc vẫn là ô trống "(owner)" (`PLAN.md:302-365`).
- **Vì sao đáng sửa:** mọi quyết định hiệu năng ở T1-T3 và T8 là đoán cho tới khi thời gian khung hình được ghi lại. FPS trung bình che đúng thứ bạn cảm thấy: giật và khựng.
- **Đề xuất:** (1) bảng F3 ở mọi cảnh: thời gian khung hình hiện tại, trung bình, tệ nhất trong 2 giây, 1 % thấp, số lần vẽ, bộ nhớ video, đồ thị 120 mẫu. (2) Nhật ký giật: khung nào trên 33 ms ghi một dòng vào `user://perf/hitches.log` với giờ, cảnh, vị trí và chuỗi "đánh dấu" cuối. (3) `tools/bench_roam.gd`: lái xe trên ray theo tuyến BE6 tới campus, ngày và đêm, mỗi mức chất lượng, ghi CSV.
- **Game tham khảo:** "Run Benchmark Tests" của GTA V; đồ thị thời gian khung hình của Steam Deck.
- **Tác động / Công sức:** 3 (là thứ mở đường, làm T1, T2, T3, T10 chứng minh được) / S cho 1 và 2, M kèm 3. Độ chắc: cao.

#### Kỹ thuật T5. Đường phát hành đã cũ và không khớp với điều bạn tin về dự án

- **Hiện tại:** repo đã push và có đường phát hành kiểu công khai: tag `v1.0.0` (commit a0e51c6, 2026-10-20) trên remote, `release.yml` dựng và phát hành cho mọi tag `v*`, `README.md:11-19` bảo người chơi tải từ Releases; main hiện vượt tag đó 591 commit. Bản xuất cục bộ gần nhất là 2026-10-20 (`build/windows/FPTU-Student-Simulator.exe`), trước bản đồ thật, truyện, vũ khí, cảnh phim; chưa bản xuất nào được chạy thử từ đó. Cấu hình xuất thì ổn trên giấy (`export_presets.cfg:9-11`). Ba thứ sẽ khác trên máy khác: không có nhạc nào (mọi ô đọc `user://music`, `scripts/cine/CineAudio.gd:11,39-45`); động tác cảnh phim khác vì 32 file Mixamo nằm trong `assets/local/mixamo` bị git bỏ qua và loại khỏi bản xuất (`scripts/cine/CineRetarget.gd:22`), bản chia sẻ rơi về clip Quaternius và thế tay bằng code; biên dịch shader lần chạy đầu. Nhãn phiên bản trong menu sai: "v4 · cốt truyện TOOL ĐEN (Ngày 0)" (`scripts/MainMenu.gd:254`).
- **Vì sao đáng sửa:** nếu hôm nay bạn đưa một file zip cho bạn bè, không ai biết nó có chạy không, nó không có nhạc, cảnh phim ở tầng dự phòng. Và nếu repo GitHub là công khai thì game đã "phát hành" ở dạng bốn tuần tuổi.
- **Đề xuất:** (1) bạn kiểm repo công khai hay riêng tư và có trang Release v1.0.0 không. (2) `tools/export_check.sh`: xuất rồi chạy file exe từ thư mục sạch, tìm `ERROR:` trong log; thêm một bài chạy thử truyện tới lúc vào đi tự do. (3) Đặt `application/config/version`; thêm `CHANGELOG.md`. (4) Nhạc cho người khác: trang "Nhạc của bạn" mở `user://music` và liệt kê từng ô còn thiếu hay đã có; tùy chọn kèm một bộ mặc định giấy phép tự do. (5) Mixamo: quyết một lần, chấp nhận tầng dự phòng hoặc đưa clip đã nhập vào bản xuất; cần đọc lại điều khoản hiện hành của Adobe (reviewer chưa kiểm).
- **Game tham khảo:** đài "MP3 player" của Vice City bản PC và "Self Radio" của GTA V.
- **Tác động / Công sức:** 4 nếu game được chia sẻ (0 nếu không bao giờ) / M. Rủi ro: repo công khai có tên thương hiệu và tên bạn trong commit là câu hỏi về riêng tư và nhãn hiệu. Độ chắc: cao về repo và bản dựng; bản xuất chưa được chạy.

#### Kỹ thuật T6. Dữ liệu của bạn chỉ có một bản, và test dùng chung thư mục người dùng thật (đã xử lý một phần)

- **Hiện tại (theo bản gốc):** nhạc (806 MB), âm thanh riêng (4,5 MB), bản lưu truyện và ảnh chụp cảnh chỉ nằm trong `%APPDATA%\Godot\app_userdata\FPTU Student Simulator- Godot 4 Edition\`; clip Mixamo chỉ nằm trong `assets/local/mixamo`. Test không cửa sổ chạy với cùng thư mục người dùng: 81 file test dùng `user://`, vài cái không dọn (`tests/test_night_building.gd:431,598` tạo `user://test_wc_none_<pid>/` và `user://test_wc_sfx_<pid>/`, chỉ xóa một file ở `:613`). Test còn ghi log engine vào `user://logs` của bạn và xoay vòng nó, nên log của một phiên chơi bị crash sẽ bị lần chạy test sau ghi đè.
- **Cập nhật sau khi bản review viết xong:** các worktree cũ và tên nhánh đã merge đã được dọn. Nhạc, sfx và bản lưu của bạn giờ có một bản sao đã kiểm trong `.claude/backup/2026-11-17/`, kèm công thức cắt nhạc trong `docs/dev/MUSIC_CUTS.md`. Vậy phát hiện "một bản duy nhất" đã được xử lý một phần: có một bản sao một lần, chưa có script sao lưu lặp lại được.
- **Vì sao đáng sửa:** một lần hỏng đĩa, một lần Windows xóa dữ liệu ứng dụng, hay một test bất cẩn là mất các bài đã chọn và tiến độ truyện.
- **Đề xuất còn lại:** (1) `tools/backup_owner_data.bat` chép sang ổ khác hoặc thư mục đồng bộ đám mây bạn chọn, kèm bảng kê (tên, cỡ, SHA-256) trong `docs/owner_media_manifest.txt`. (2) Test: một hàm phát thư mục tạm dưới `OS.get_cache_dir()` và xóa khi thoát; `tools/regress.sh` báo hỏng nếu `user://` có thêm mục `test_*`. (3) Test truyền `--log-file` riêng. (4) Luật agent: file cần giữ không nằm trong scratchpad của phiên.
- **Game tham khảo:** Hollow Knight giữ `user1.dat` kèm các bản `.bak` xoay vòng.
- **Tác động / Công sức:** 3 / S. Độ chắc: cao.

#### Kỹ thuật T9. Chạy hồi quy đủ mất 40 phút chủ yếu vì test chạy theo giờ thật, từng cái một

- **Hiện tại:** `tools/regress.sh:11-15` chạy 135 test nối tiếp và không ghi thời lượng. 77 test đặt `Engine.max_fps = 60`, việc này cũng ghim lượt chạy không cửa sổ vào giờ thật; 43 test tự dựng thế giới mở. Máy có 6 nhân, 12 luồng.
- **Vì sao đáng sửa:** người chơi không thấy, nhưng nó quyết định một buổi tối chạy được bao nhiêu vòng sửa rồi kiểm.
- **Đề xuất:** in giây mỗi test và ghi `durations.tsv`; hai làn (cổng hiệu năng và test hay chập chờn chạy riêng trước, còn lại 3 cái một lúc), ước khoảng 15 phút; thử `--fixed-fps 60` trên năm test chậm nhất; file `tests/TAGS.tsv` để "chỉ test bị ảnh hưởng" là một phép tra.
- **Game tham khảo:** không áp dụng.
- **Tác động / Công sức:** 3 cho tốc độ phát triển, 0 cho người chơi / S cho việc in thời lượng, chia hai làn và file thẻ; thử `--fixed-fps` là M. Độ chắc: cao về nguyên nhân; con số 15 phút chưa đo.

#### Kỹ thuật: mục nhỏ và phần trả lời thêm

- T7, lưu game (tác động 2, S): ghi tại chỗ, đổi phiên bản là bỏ bản lưu trong im lặng (`StoryDirector.gd:344-357`), thoát bỏ qua tự lưu (`StageManager.gd:499-500`, `scripts/MainMenu.gd:551-552`; Alt+F4 cũng vậy). Đề xuất một hàm `SaveFile.write(path, cfg)` ghi ra `.tmp` rồi đổi tên, giữ `.bak`; chuỗi `migrate_vN_to_vN+1`; xử lý `NOTIFICATION_WM_CLOSE_REQUEST`. Trùng với Giao diện 3 và 9.
- T8, crash khi thoát, mã 139 (tác động 2 hôm nay, 3 như bảo hiểm; S đến M; độ chắc trung bình, chưa xác định nguyên nhân): mã 139 sau `SUCCESS` đang được coi là qua (`docs/qa/FLAKY_TESTS.md:23`); ghi chú engine thấy nó cả trên dự án rỗng ở 4.7.1 và 4.7.2. Hai nguyên nhân khả dĩ: một cuộc đua lúc tắt của engine 4.7.x, và các mối nguy phía dự án (tác vụ luồng phụ không được chờ khi thoát ở `StoryAudio`, `ImpactAudio`, `SwordAudio`, `DialogueVoice`; 167 `static var`). Đề xuất: giữ 60 dòng cuối của mọi log kết bằng 139, một script `tests/exit_probe.gd` chạy 30 lần ở mỗi biến thể, và một `GameFX.shutdown()` duy nhất.
- T10, dựng nhân vật trên luồng chính (tác động 2-3, S đến M; độ chắc thấp cho tới khi đo): một người đi đường mất khoảng 15 ms (`PedestrianSpawner.gd:11-13`), nên một lần dựng mới là một khung rớt ở 60 khung hình; khi chạy xe nhanh vòng người nạp liên tục. Xác nhận bằng nhật ký giật của T4 trước; nếu đúng thì dựng sẵn kho người dưới thẻ tải.
- T11, biên dịch shader lần chạy đầu trên máy khác (tác động 2 với bạn bè, 0 với bạn; độ chắc trung bình): chưa có làm nóng; bạn không bao giờ thấy vì bộ đệm đã ấm. Ưu tiên thấp: sau khi có T4, xóa hai thư mục đệm một lần và đọc nhật ký giật của phiên đầu.
- Chi phí GPU nằm ở đâu (ước tính từ code): số điểm ảnh phải tô đứng đầu, bóng mặt trời thứ hai; đèn, hình khối gộp và đám đông đều được kiểm soát tốt. Lãng phí nhỏ: bức xạ bầu trời 64 mẫu được tính lại cho mỗi `Sky` mới (`project.godot:54-55`, `ViceStyle.gd:392-406`) dù vật liệu Vice tắt phản chiếu.
- Sức khỏe code đáng làm: tách khối cài đặt khỏi `GameFX` trước khi thêm các tùy chọn T1; dời phần tìm chỗ dựng cảnh phim (`FreeRoam.gd:1466-1880`) ra file riêng; bảy bản sao của một kiểu đệm âm thanh gom về một `AudioBank`; ba hàm tải ảnh và hai hàm tải WAV gom làm một; bảng mục tiêu HUD dựng bốn lần. Không tìm thấy code chết. Kiểu hình "classic" là đường lớn duy nhất ít dùng; giữ nó là gấp đôi bề mặt phải thử look (bạn quyết).
- Dọn đĩa: `build/` (173 MB, bản xuất cũ) và `.godot.zip` (22 MB) xóa được; `reference_data/msbuildings/vn_132230111.csv.gz` (187 MB) nên chuyển sang ổ sao lưu; khoảng nửa `.git` (355 MB) là 153 ảnh chụp trong `docs/preview`, đừng viết lại lịch sử, chỉ ngừng thêm ảnh vào git; năm thư mục người dùng thừa của thử nghiệm agent cũ (112 MB) bạn xóa được; nhánh `proto-cine` là nhánh cũ duy nhất còn lại. Thêm `.gitattributes` với `*.import text eol=lf`.
- Danh sách sẵn sàng phát hành (nếu bạn quyết định chia sẻ): OSM và Microsoft đã ghi công đúng; Quaternius CC0 ổn; thiếu giấy phép Godot (MIT) trong game và file zip, nên thêm bảng "Giấy phép"; tên thương hiệu thật cần đổi trước bản công khai; chưa ký mã (chấp nhận được cho bản bạn bè); cấu hình tối thiểu nên ghi sau khi đo bằng T4.

### 4.9 Bài học từ game khác (`references.md`)

Bản này có dùng công cụ web. Các wiki lớn từ chối truy cập trực tiếp nên vài con số đến qua tóm tắt tìm kiếm; các ý đánh dấu [memory] trong bản gốc là reviewer nhớ lại, con số chính xác chỉ nên coi là xấp xỉ. Reviewer không đọc code; nơi nào nêu tên file thì đó là gợi ý cho người làm.

#### 12 cơ chế đáng mượn nhất (đã xếp hạng)

| # | Cơ chế | Lấy từ | Đặt vào đâu | Cỡ | Vì sao hạng này |
|---|---|---|---|---|---|
| 1 | Danh sách trò nghịch theo khu, phần thưởng là phản ứng của người xung quanh | Untitled Goose Game | BE6 trước, rồi Vincom và campus; một trang điện thoại | M | Trả lời thẳng "nhiều trò nghịch"; dùng lại người đi đường, vũ khí hài, emote |
| 2 | Màn học thành lớp có cấp, mỗi cấp trả một mở khóa cho đi tự do hoặc chiến đấu | Bully | Màn học, chế độ truyện | M | Nối lại cả một khối nội dung có sẵn với game chính |
| 3 | Một trang hoàn thành có phần trăm và thưởng theo mốc 25 / 50 / 75 / 100 % | Yakuza 0, Vice City | Điện thoại | S | Rẻ nhất; làm mọi hệ khác hiện ra và đếm được |
| 4 | Đòn kết thúc theo vật đường phố hài, có đánh dấu | Sleeping Dogs, Yakuza | Cận chiến mọi nơi | M | Nhắm vào "đánh không đã" bằng phần thưởng dễ đọc và đa dạng |
| 5 | Thang truy nã mỗi sao thêm một kiểu người đuổi, cộng trốn, đổi áo, xin lỗi | GTA, Bully | Hệ truy nã | M | Biến bộ đếm 3 bậc thành đồ chơi có lối thoát |
| 6 | Chuyện phụ bắt đầu khi đi ngang, 8-10 chuyện, chia sẵn ô theo giọng | Yakuza, Bully | BE6, Vincom, campus | M đến L | Cách mạnh nhất chữa "trống giữa các nhiệm vụ"; chi phí là viết |
| 7 | Thang việc phụ có lợi thế vĩnh viễn ở mốc định sẵn | Vice City, Saints Row 2 | Giao hàng, đua, hạ gục, Vovinam đường phố | S đến M | Thay thưởng chỉ có màu bằng động từ mới |
| 8 | 30 món sưu tầm theo bậc, đem cho một người thầy để học đòn | Vice City, Sleeping Dogs | Cả bản đồ; thầy Vovinam | S đến M | Cho việc lang thang một đích và một cảnh nhân vật |
| 9 | Vật đùa và vật đập được, chung một màu "chơi được" | Hit & Run, Just Cause | BE6, Vincom, campus, đường | S đến M | Mật độ rất rẻ; tăng độ dễ đọc |
| 10 | Đồ ăn đường phố cho hiệu ứng tạm, ba ô, thực đơn nằm trong danh sách hoàn thành | Sleeping Dogs, Yakuza | Quán ở BE6, Vincom, căn tin | S đến M | Hương vị địa phương kèm lý do cơ chế để dừng lại |
| 11 | Một kẻ phục kích lặp lại có thang hạng | Yakuza Kiwami | Đi tự do | M | Một nhân vật hài làm sống cả bản đồ |
| 12 | Khung buổi tối và đi chơi với đồng minh qua tin nhắn, 4 đồng minh x 3 bậc | Persona 5 | Lịch 7 ngày, điện thoại | M đến L | Cho tuần một nhịp; rủi ro thiết kế lớn nhất trong mười hai |

Sát phía sau: gõ mã gian lận làm đồ chơi (S), đài radio từ nhạc của bạn (S đến M), cầu nhảy đặc biệt (S), trang phục là kỹ năng (M), câu hỏi trong lớp (S), ca làm xe nâng (S đến M).

Ba thứ reviewer sẽ làm trước: trang hoàn thành (một ngày công, sau đó hiển thị mọi thứ thêm về sau), danh sách trò nghịch BE6 (thứ bạn gọi tên), màn học thành lớp học.

Chi tiết đáng chú ý của vài cơ chế:

- Thang truy nã (hạng 5): game đang có 3 sao ở 4 / 12 / 25 điểm, khác nhau chủ yếu về số lượng (2 / 4 / 6 bảo vệ, 1 / 2 / 3 xe cảnh sát; `scripts/wanted/WantedDirector.gd:25-46`). Thang hài đề xuất: bậc 1 bảo vệ chỉ quát và chạy theo; bậc 2 bảo vệ đi bộ cộng một xe, cố tóm; bậc 3 xe cảnh sát ép và "chốt chặn" bằng cọc tiêu; bậc 4 (mới) cả xóm tham gia, cô cầm chổi, xe loa đọc tội; bậc 5 (mới) "đội đặc nhiệm" hài, ban kỷ luật trường đi xe golf. Lối thoát: trốn (dùng lại `scripts/horror/HidingSpot.gd`), đổi áo hoặc mũ ở BE6 để hạ một sao, emote "xin lỗi" ở một sao.
- Trò nghịch (hạng 1): mỗi trò chỉ cần một trạng thái người đi đường "để ý / đuổi / bỏ cuộc", một tương tác đồ vật, một động tác phản ứng và một câu gõ chữ. Ví dụ của bản này: bom thối trong thang máy đầy người, bấm còi tới khi bảo vệ ngủ gật ngã ghế, trộm chổi của cô hàng xóm, khiến năm người bắt chước "Siuuu".
- Mã gian lận gõ phím: game có gốc là màn gõ phím và truyện nói về tool gian lận; gõ từ khi đi tự do ("DAUTO", "MUAROI", "SIEUNHAY") cho đầu to, trọng lực thấp, mưa; dùng mã thì thẻ hạng kế đóng dấu "ĐÃ DÙNG TOOL". Mã không bao giờ mở kết.
- Bài học từ game indie Việt gây sốt (bằng chứng mỏng hơn, chủ yếu từ báo): "Quán Phở Anh Hai" được khen vì chi tiết đời thường (ghế nhựa xanh, ống đũa, biển đỏ chữ vàng, tờ rơi khoan cắt bê tông) trong khi báo viết thẳng rằng đồ họa không phải điểm hút. Từ đó: thêm đồ trang trí vẽ bằng code kiểu ấy cho BE6 và hành lang (chữ "KHOAN CẮT BÊ TÔNG" số bịa, băng rôn đỏ, bảng "CẤM ĐỔ RÁC", thẻ mật khẩu wifi dán ở quán, bảng thông báo sảnh chung cư); đặt cho các nơi hư cấu một địa chỉ dễ nhớ; viết cho mỗi nhân vật có tên một câu cửa miệng; kết mỗi cảnh hù bằng một nhịp hài; thiết kế vài khoảnh khắc 10 giây dễ cắt clip. Không nhắc tới người thật.

Các điều nên tránh mà bản này rút ra nằm ở mục 6.

#### 13 quy tắc để một thế giới mở nhỏ thấy giàu

1. Mật độ thắng diện tích. Trước khi thêm bản đồ, thêm công dụng thứ hai cho một nơi đã có (Bully, Kamurocho).
2. Khoảng 40 giây di chuyển có một thứ để ý (đội thế giới của The Witcher 3). Trên xe ở khoảng 15 m/s là một điểm mỗi 600 m; đi bộ là một điểm mỗi 150 m. Luật nói về thứ thấy trong thế giới, không phải biểu tượng trên bản đồ.
3. Mỗi nơi có một hoạt động không nơi nào khác có: BE6 là trò nghịch và hàng xóm; Vincom là đồ ăn và trò đùa ở khu trò chơi; hành lang đường là việc trên xe và cầu nhảy; campus là lớp học và đấu võ.
4. Chen vào lộ trình chứ đừng chỉ đánh dấu nó: trộn hoạt động có đánh dấu với sự kiện kích hoạt khi tới gần.
5. Người có tên, gặp lại nhiều lần thắng đám đông vô danh. Mười người quen có tên đáng giá hơn thêm một trăm người đi đường.
6. Phần thưởng nên đổi điều người chơi làm được. Màu sắc và con số đứng sau.
7. Một sổ cái cho mọi thứ: danh sách hoàn thành cho biết thế giới hữu hạn, đếm được, đáng làm hết.
8. Cùng một nơi ở giờ khác là nội dung mới: cho ngày, tối và đêm kinh dị những người và hoạt động khác nhau trên cùng con phố.
9. Đi lên và đi vào trước khi đi ra: một sân thượng BE6, một hầm xe, một chuyến thang máy thêm được nhiều hơn một dãy phố nữa.
10. Dùng vật lớn làm mốc và vật vừa để che thứ phía sau, để bản đồ lộ ra từng bước (Breath of the Wild): tòa tháp làm mốc; băng rôn, cây, sạp hàng làm vật che.
11. Phản ứng là phần thưởng (Untitled Goose Game).
12. Chi tiết địa phương rẻ hơn độ tinh xảo và đi xa hơn (Phở Anh Hai).
13. Một ngôn ngữ hình ảnh cho "cái này chơi được": ánh đỏ ở Sleeping Dogs, một kiểu sơn ở Just Cause.

## 5. Đang tốt, nên giữ nguyên

Gộp từ danh sách "đừng đụng" của các reviewer, để không ai sửa nhầm.

**Hình ảnh và dựng thế giới**
- Bảng look của `ViceStyle` (`scripts/ViceStyle.gd:67-98`): mỗi buổi một bộ trời, nắng, sương, ánh nền, tông màu, có ghi lý do từng ngưỡng. Hậu kỳ tiết chế (không hạt, không viền tối thường trực): đừng thêm.
- `LookPresets` xếp lớp look nhiệm vụ lên look nền và gỡ ra sạch.
- `NightRoads`: hàng trăm cột đèn là MultiMesh, chỉ 4 đèn thật đi theo camera. Đừng thêm đèn thật cho từng cột (đồ họa và kỹ thuật cùng nêu).
- Khối nhà gộp, tầm nhìn theo khoảng cách, va chạm gọn trong `MapBuilder`: lý do bản đồ thật 4 km chạy được (đồ họa và kỹ thuật cùng nêu).
- Đầu PS2 có 8 ô biểu cảm và biết chớp mắt; dàn phản diện nhận ra qua dáng.
- Viền `Readability` và màu báo đòn cố định nghĩa: trả lời đúng lời chê "tôi còn chả tìm thấy chúng".
- Campus FPT dựng riêng, là chuẩn BE6 nên đạt tới; mọi màn học đều đặt trong cùng campus này.

**Thế giới mở**
- Đám đông ba tầng và xe tái sử dụng, cùng kỷ luật hiệu năng của chúng (thế giới mở và kỹ thuật cùng nêu).
- Chuỗi truy nã: dấu "BỊ TÓM!", cảnh phim, việc công ích áo cam có câu meme; Mr.T nhập cuộc đuổi trong trường ở hai sao.
- Ba vũ khí hài: dép tổ ong boomerang, sầu riêng tạo đám mùi làm xe dừng, loa kẹo kéo làm người nhảy.
- Đua phụ: đối thủ có tên và dáng, dây chun giữ họ trong khung hình, bục nhận giải.
- Giai điệu còi làm cả phố reo; người xem phản ứng với Siuuu.
- Bí mật ban đêm là cơ hội thứ hai cho bằng chứng đã lỡ, nằm trong truyện và buồn cười (thế giới mở và nhiệm vụ cùng nêu).
- Radar có nhãn và tên khu; cứu khỏi kênh; cột truyện, dòng mục tiêu và thẻ ngày luôn rõ bước kế.

**Điều khiển và chiến đấu**
- Công thức "đòn trúng": ba mức, đứng hình 40 / 80 / 150 ms có trần, một đồng hồ giữ nhịp thời gian (`scripts/combat/Impact.gd:47-63`); `FxPool` gom hạt có ngân sách.
- Nền tảng đi bộ: nhảy trễ mép, đệm nhảy, bước lên bậc, ba mức tiếp đất, nghiêng khi rẽ.
- Camera đi bộ xử lý va chạm; chuột luôn thắng tự xoay.
- Lượt tấn công: nhiều nhất 2 địch ra đòn cùng lúc, số còn lại đi vòng và khiêu khích; địch không đánh người đang nằm sàn.
- Quật, ném, vũ khí nhặt được: đúng đồ nghề "Nobody".
- Chiến đấu trên xe sau các sửa từ playtest (trợ đá, giữ vị trí hai bên, dây xích, đá phản).
- Khung công bằng của đấu súng: ánh lóe trước mọi viên đạn không bị độ khó rút ngắn.
- Luồng thử lại: thẻ thua nhận [Enter] hoặc [R], về checkpoint của đợt với đầy máu.
- Góc nhìn theo tốc độ trên xe đã đủ mạnh: đừng thêm.

**Nhiệm vụ và cảnh phim**
- Độ dài cảnh phim 4-26 giây, mỗi cảnh một miếng hài; chơi và xem xen nhau tốt. Đừng cắt ngắn thêm.
- Checkpoint theo đợt ở các trận đánh, đấu súng, rượt xe và cano; tự thử lại 3,5 giây của trận drift.
- Bị thấy khi lén thì thành đánh nhau chứ không thua.
- Đoạn giới thiệu và thẻ phản diện chỉ phát một lần; mọi cảnh phim bỏ qua được.
- Ngày 6 là quãng xả hơi trước hồi kết; Ngày 4 trộn suy luận, ném đồ ăn và kinh dị.
- Hết giờ lựa chọn thì game chọn phương án trung thực kèm một câu hài; đồng hồ Ngày 7 trả giờ khi thử lại.
- Quán trà sữa tự công bằng hơn sau mỗi ca thử lại: bản năng đúng, đáng chép sang chỗ khác.
- Đường ống chuyển cảnh phim (bảng chỗ đứng nướng sẵn, chuẩn bị trước, dựng diễn viên dưới màn đen): vụ đứng hình 2-17 giây cũ đã được xử lý.

**Giao diện**
- Lời nhắc theo ngữ cảnh trong nhiệm vụ ("[E] Hạ gục" trên kẻ đang choáng, "[Ctrl] nấp" gần vật cản, lời nhắc QTE lớn).
- `RouteGuide` và `OffscreenMarkers`: chỉ cần đem ra dùng khi đi tự do.
- Phát cảnh phim: phụ đề 26 px có viền, gõ theo tiếng blip, giữ để bỏ qua có vòng tròn.
- Tự lưu và kiểm hợp lệ: lưu sau mỗi cảnh, bản lưu sửa tay không thổi phồng được bằng chứng hay hạng, bản lưu cũ được chuyển đổi.
- CHỌN CẢNH: tua có sao lưu, phòng chiếu, tab KẾT THÚC, mặc định an toàn "THÔI".
- "Giảm hù dọa" (khoảng 30 script đọc) và "Chế độ Dễ" qua một `Difficulty.pick`, đổi được lúc nào cũng được.
- Dáng HUD Vice, radar, tên khu mờ dần, thẻ "NGÀY N · CÒN M NGÀY"; điện thoại; bốn thanh âm lượng.

**Âm thanh**
- `MusicDirector`: tải trên luồng phụ, chuyển mờ, bài đi tự do phát tiếp chỗ đã dừng, thiếu file thì im lặng, không tổng hợp.
- Giọng blip có đường cao độ theo dấu thanh tiếng Việt: ý tưởng âm thanh độc đáo nhất của game.
- Chuỗi thay thế: mọi tiếng thay được bằng file trong `user://sfx`.
- Trộn kinh dị: hạ nhạc trước cú hù, nhịp tim theo khoảng cách, mọi tiếng nhỏ hơn 6 dB khi bật "Giảm hù dọa".
- Tiếng xe (cao độ theo tốc độ và ga, gió, drift) và giai điệu còi.
- Nhạc cảnh phim cắt theo nhịp (`tools/music/beatfit.py`).

**Màn học**
- Các đoạn dựng sẵn đợt 2 của Màn 1 (xe buýt tạt đầu, kẹt xe, đường ngập) có báo trước và có số cho Thường và Dễ: là khuôn mẫu cho các màn còn lại.
- Chuỗi sát nút và bảng của nó.
- Luật lõi của Màn 6 trong `TypingCore` và đoạn Git conflict; chỉ nên thêm, không đổi.
- Vòng bằng chứng của Extra: quan sát, chụp trong lúc có dấu hiệu, đối chiếu luật, lập biên bản.
- Cửa hàng dùng bàn phím ở Màn 5 và câu đố ngân sách; thẻ chuyển cảnh có đồng hồ lăn; cảnh quay chậm đòn kết thúc Màn 4 và tiếng trống theo nhịp.

**Kỹ thuật**
- Làm nóng âm thanh trên luồng phụ: không tổng hợp hay đọc file trong một khung hình.
- Kỷ luật theo khung hình: không tìm node hay cấp phát trong các hàm chạy nóng, HUD cập nhật 5 lần mỗi giây.
- Danh sách đưa vào và loại ra của cấu hình xuất.

## 6. Đã cân nhắc và không nên làm

**Đồ họa**
- SDFGI, SSAO, SSIL, sương thể tích ở kiểu Vice: tốn nhất trên laptop và ngược với nét phẳng PS2.
- Vệt sáng PS2 (VC-7): rủi ro nhất trên GPU laptop, bạn đã bỏ, và vệt nhòe làm khó đọc.
- Normal map hay texture PBR; viền toon ở kiểu Vice: ngược hướng mỹ thuật; viền sáng đã lo việc dễ đọc.
- Phản chiếu thật cho nước và đường: vệt đèn kéo dài cho gần hết hiệu quả với chi phí gần bằng không.
- Chu kỳ ngày đêm có mặt trời chạy: truyện tự đặt giờ, chuyển mờ ngắn là đủ.
- Mô hình riêng cho từng tòa nhà: đa dạng nên đến từ atlas, màu nhuộm và biển.
- Nhân vật mượt, nhiều đa giác hơn: lỗi nổi tiếng thứ hai của bản Definitive Edition.
- Texture ảnh chụp hoặc AI phóng to: trái ràng buộc và trái phong cách.

**Thế giới mở**
- Bất động sản và cơ sở kinh doanh kiểu Vice City: sai tầm vóc và giọng điệu cho một sinh viên.
- Đồng hồ chạy thật với thời khóa biểu và lịch NPC: lớn, nhạy hiệu năng; khung ban ngày tự do cho gần hết cảm giác.
- Sương che bản đồ: bản đồ là địa lý thật bạn đã biết.
- Khóa tám vũ khí đang có sau các mở khóa: lấy mất đồ chơi bạn đang thích.
- Karaoke với giai điệu tổng hợp: phá luật không nhạc bằng code.
- Nội thất (mall, căn hộ của bạn): hình khối nặng; căn hộ cố ý không dựng.
- Lịch cứng có nội dung bỏ lỡ vĩnh viễn (Persona đầy đủ): bạn ít thời gian, không gì nên mất hẳn.
- Cướp ô tô và xe khác: chiếc xe máy là xe của chính bạn, bản sắc đó đáng giá hơn sự đa dạng.
- Cầu nhảy: bản thế giới mở ghi xe bị ép xuống sàn mỗi khung hình nên muốn bay thật phải sửa vật lý; bản cảm giác điều khiển cũng ghi xe không có cú nhảy riêng. **Bất đồng:** bản game tham khảo vẫn đề xuất 8-10 dốc nhảy có quay chậm (xếp ở nhóm "sát phía sau").

**Điều khiển và chiến đấu**
- Ô tô lái được: mô hình xe hiện là một tốc độ vô hướng theo mũi xe; ô tô thật là việc lớn cho thêm một cách băng qua cùng bản đồ.
- Chuyển xe máy sang vật lý vật rắn: phá công chỉnh Màn 1, rượt đuổi, các trận đấu và đua phụ.
- Ragdoll vật lý: cú lộn hài hợp nét PS2, không tốn gì, không bao giờ phạm luật không máu me.
- Nút khóa cứng mục tiêu; thanh sức hoặc thanh thế đỡ cho người chơi kiểu Sifu.
- Mẫu giật súng và màn hình chỉ số vũ khí: sai giọng cho dép, sầu riêng và loa karaoke.
- Bắn từ trên xe: cần ngắm trên camera khóa theo xe, thêm bộ động tác và luật truy nã; đá là động từ của xe.
- Tay cầm đầy đủ ngay bây giờ (cảm giác điều khiển và giao diện cùng nêu): làm thanh độ nhạy trước, bảng đầu vào khi tiện.

**Nhiệm vụ**
- Kinh tế tiền và cửa hàng cho truyện: hệ lớn phải cân cho một truyện 2 giờ. **Bất đồng** với bản thế giới mở (xem Gói 6 và mục 7).
- Nhiệm vụ khác nhau theo từng lựa chọn: gấp đôi nội dung và đụng cảnh phim vừa làm lại.
- Hệ social-link đầy đủ kiểu Persona; cây hội thoại; thêm kết hoặc thêm ngày.
- Bỏ cơ hội thứ hai ban đêm để bằng chứng "có giá": phạt người ít thời gian.
- Dời màn bắn thùng lên trước trận súng đầu làm bài dạy: thứ tự truyện phụ thuộc vào nó.
- Bỏ hạng: giữ, chỉ đổi cách trình bày.

**Giao diện**
- Màn hình đổi phím đầy đủ và bản địa hóa tiếng Anh đầy đủ ngay bây giờ.
- Nhiều ô lưu tay: CHỌN CẢNH có tua đã lo, sao lưu xoay vòng lấp chỗ hở.
- Shader lọc mù màu: sửa hai tín hiệu chỉ dựa vào màu rẻ hơn và tốt hơn.
- Thanh cỡ HUD hoặc danh sách độ phân giải; "hệ điều hành" điện thoại đầy đủ có ứng dụng.
- Tân trang HUD các màn học cũ bằng tay.

**Âm thanh**
- Lớp nhạc tách rời cho nhạc thích ứng: bài của bạn là bản phối hoàn chỉnh, không có lớp để tách.
- Nền thành phố hoặc đám đông tổng hợp hoàn toàn: nhiễu nắn thành "xe cộ" nghe như rè.
- Tổng hợp tiếng máy theo thời gian thực; tia che khuất, HRTF, Doppler cho xe; vùng vang `Area3D` khắp bản đồ.
- `AudioServer.playback_speed_scale` cho quay chậm: làm chậm cả nhạc của bạn và phá đồng bộ cảnh phim.
- Giọng nói thu sẵn hoặc sinh ra cho người đi đường, hàng rong hay dàn nhân vật: phá luật không dùng giọng thật.

**Màn học**
- Màn hình GPA cuối ngày như đặc tả cũ: chuỗi "một ngày bảy màn" không còn trong menu.
- Dây chun cho đối thủ giành chỗ đỗ: đánh bóng cái nửa nên bỏ.
- Chuyển cả loạt màn sang `CameraDirector` và `LookPresets`: các cảnh ngồi hoặc nhìn từ trên được lợi ít.
- Phần thưởng lớn phá cân bằng (gấp đôi sát thương, thêm mạng).
- Nhạc nền tổng hợp cho nhịp Vovinam: trái luật; tiếng trống đã giữ nhịp.
- Bảng xếp hạng trực tuyến; giữ câu đố IT ở Màn 3 bằng cách thêm câu hỏi.

**Kỹ thuật**
- Occlusion culling hoặc LOD lưới: hình khối đã gộp và ít đa giác.
- Đổi sang Jolt, bộ dựng hình Mobile hay Compatibility: mỗi cái đổi hành vi hoặc hình trên 135 test để lấy một lợi ích chưa đo.
- Shader Baker của 4.5: gần như mọi vật liệu tạo lúc chạy nên không có gì để nướng.
- Nướng thế giới dựng bằng code ra file `.scn`: thêm một bước nướng dễ lỗi thời.
- Refactor lớn các builder 2.000 dòng; viết lại lịch sử git để thu nhỏ `.git`.
- Nâng tần số vật lý lên 120 hoặc 144 Hz: nhịp lối chơi và test đếm khung vật lý 60 Hz khắp nơi.

**Bài học "nên tránh" từ game khác**
- Lặp lại giả làm tiến bộ (cấp 5 của một lớp là cấp 1 làm nhanh hơn): đổi luật theo cấp, đừng chỉ đổi tốc độ.
- Đồng hồ cằn nhằn, lôi người chơi vào lớp; dắt tay tới mức cấm chơi; nội dung bỏ lỡ không báo trước.
- Gặp ngẫu nhiên chặn đường đi; nhiệm vụ bám đuôi chậm; mục hoàn thành cần hàng giờ trò may rủi.
- Thua là bị gửi về bên kia bản đồ; chỉ số phải "bảo dưỡng" (chỉ tăng, không giảm).
- Danh sách sưu tầm phình to (30 món, không phải 100); một hệ chiến đấu thứ hai yếu hơn.
- Mọi nhiệm vụ là một chuyến lái tính giờ; sandbox không có danh sách; phá hủy làm tốn khung hình.
- Bản dựng nặng, crash trên máy yếu; mượn tranh không xin phép.

## 7. Việc cần bạn quyết

1. **Tên thương hiệu thật còn trong chữ và texture.** 7-Eleven (chữ ở Màn 5, biển `seven_eleven_sign.png` trên tòa campus, dùng cả tên và sọc màu), VinBus (`prop_bus_side_vinbus.png`), Monster Energy, Sting, Indomie, Viettel, Apple Watch, Passio trong các màn học; Highlands Coffee và Vincom Mega Mall trong `mapdata.json` (HUD đã đổi tên Vincom); texture chưa dùng `vinhomes_facade.png` (Highlands, WinMart+, GS25) và `shop_bachhoaxanh.png`. Chúng được vẽ bằng code chứ không chép logo, và luật ghi là "tài sản thương hiệu", nên ba reviewer (đồ họa, màn học, kỹ thuật) đều để bạn quyết. Gợi ý của họ: đổi sang tên trong thế giới game ("Cóc Mart 24h", nước tăng lực "Quái Thú"), vẽ lại biển với màu khác, và bắt buộc đổi trước một bản công khai. Tên nơi chốn và trường (FPT, HUTECH, Vinhomes; "FPTU" nằm trong tên game) là phán đoán kiểu fan-work của riêng bạn.
2. **Các gói tài nguyên cần bạn cho phép tải:**
   - Quaternius "Ultimate Modular Men" và "Women" (CC0): thêm thân người; danh sách cần kiểm lúc tải.
   - Kenney "Car Kit" (CC0): ô tô, nếu không muốn dựng bằng code.
   - Kenney "Impact Sounds" (CC0): bước chân, cú đấm, va kim loại; nội dung gói là reviewer nhớ lại, cần kiểm.
   - Kenney "Interface Sounds" hoặc "UI Audio" (CC0): tiếng giao diện.
   - Bản thu tiếng phố và tiếng đông người: Freesound lọc Creative Commons 0, hoặc gói Sonniss GDC Game Audio (miễn phí bản quyền nhưng không phải CC0).
   - Phông tiêu đề "Pacifico", "Lobster", "Bungee" hoặc "Anton" (SIL Open Font License, không phải CC0).
   - Nếu chia sẻ game: bộ nhạc mặc định từ Musopen (phạm vi công cộng), Kevin MacLeod (CC BY 4.0, phải ghi công), FreePD và HoliznaCC0 (CC0), Kenney "Music Jingles" (CC0); cần kiểm giấy phép từng bài.
   - File do chính bạn cung cấp (tùy chọn): ô nhạc `roam_wanted`, nhạc thang máy Ngày 7, `user://sfx/neighbor_radio`, thư mục `user://music/radio/`.
3. **Bỏ phần giành chỗ đỗ của Màn 2** (giữ đoạn chạy làm sự kiện "trễ học"). Reviewer ghi đây là đề xuất "không đáng cứu như thiết kế" duy nhất và bạn có thể còn quý nó.
4. **"Ban ngày tự do" có lớp học và phần thưởng** (Gói 7 và 8). Cần duyệt trước vì đổi nhịp truyện và cần chuyển đổi bản lưu. Các bản khác nhau ở chi tiết: bản nhiệm vụ đặt một buổi sáng có ba cột; bản thế giới mở đặt một khung trưa, mỗi ngày một lớp; bản màn học muốn lớp năm cấp và cho làm hai lớp ở nhà; bản game tham khảo nghiêng về "lượt buổi tối" kiểu Persona. Kèm theo: có đổi luật Kết F sang "cấp 3 trở lên ở mọi lớp" không; "Uy tín" thành chỉ số thật hay bỏ chữ đó.
5. **Đi bộ tự do có giữ bài nhạc không** khi đã có tiếng nền và radio trên xe (âm thanh).
6. **Tay cầm.** Hai reviewer xếp thấp cho một người chơi dùng bàn phím và chuột, và đây là việc lớn (L, phải làm bảng đầu vào trước). Giá trị cao nếu có ngày game được chơi trên TV với bạn bè.
7. **Bản dịch tiếng Anh.** Khoảng 2.650 chuỗi trong 195 script, phần lớn công là viết lại miếng hài. Reviewer khuyên chưa làm, chỉ chuẩn bị nếu bạn quyết định chia sẻ.
8. **Đường phát hành.** Bản xuất gần nhất là 2026-10-20; repo ở trên GitHub, push gần nhất 2026-11-10, có tag `v1.0.0` và một workflow tự phát hành. Việc đầu tiên: kiểm repo đang công khai hay riêng tư và có trang Release không. Sau đó quyết: chia sẻ hay không; Mixamo (chấp nhận tầng động tác dự phòng trong bản chia sẻ, hay đưa clip đã nhập vào sau khi đọc lại điều khoản Adobe); nhạc cho người khác (trang "Nhạc của bạn" và/hoặc bộ mặc định).
9. **Mở lại VC-3 (neon, đèn cửa sổ) và phần sơn xe của VC-6**, hai việc bạn đã bỏ ngày 2026-10-23.
10. **Kinh tế Cóc Vàng:** cho tiền một vòng kiếm và tiêu (bản thế giới mở, tác động 5), hay chỉ ẩn bộ đếm (phương án tối thiểu của bản giao diện), khi bản nhiệm vụ cho rằng kinh tế là quá lớn cho truyện.
11. **Đoạn bolero tổng hợp của loa kẹo kéo:** đang được chấp nhận như tiếng vũ khí. Nếu nó phải theo luật nhạc thì loa sẽ im khi không có file `loa_keo_keo`. Tương tự, nhạc hiệu xe kem tổng hợp cần bạn phán (phương án an toàn là một bản thu hộp nhạc do bạn cung cấp).
12. **Luật kết:** Kết B có nên đòi từ chối vali không (hiện "báo Phúc + nhận vali + 4 bằng chứng" vẫn đọc thành minh oan trọn). "Số lạ": lộ mặt bằng một câu hài ở Kết A hay giữ bí ẩn có chủ đích.
13. **Chọn bằng mắt:** bộ thông số look (neon, sương, trời, mưa) qua phím thử; giới hạn 60 khung hình so với nội suy vật lý ở 144 Hz.
14. **Kiểu đi nhanh:** xe ôm giữ [T] tới cột hồng, nút "Gọi xe về BE6" trên điện thoại, xe buýt giữa các trạm đã qua; một, hai hay cả ba.
15. **Việc nhỏ về dọn dẹp:** giữ hay bỏ kiểu hình "classic" (giữ thì gấp đôi bề mặt thử look); xóa hay lưu trữ nhánh `proto-cine`; xóa `build/`, `.godot.zip` và năm thư mục người dùng thừa; chọn ổ hoặc thư mục đám mây cho script sao lưu.
16. **Trò "ăn vạ"** (lao ra trước xe chạy chậm lấy điểm hài, hoặc emote "Nằm ăn vạ"): bản game tham khảo ghi "nếu bạn thích trò đùa này".

## 8. Chưa kiểm chứng được

Cả chín bản review chỉ đọc code và tài liệu; không ai chạy game, chạy test hay dựng một khung hình nào. Sau đó đồ họa và giao diện đã được soi lại bằng 144 ảnh chụp thật (mục 3b); các mảng còn lại vẫn chỉ dựa trên code sau bản này. Cho tới lúc đó, các điểm sau là suy ra:

- **Đồ họa:** mọi câu "có lẽ trông như"; mức sáng cửa sổ 0,12 hiện nay; nhà biến mất ở xa có lộ không (phần trăm sương tính theo công thức của Godot); đám đông nhạt cỡ nào; ô tô vuông cỡ nào; chỗ trống thật giữa lề và tường ở phố dày; hiệu quả gộp của "Đêm mưa".
- **Thế giới mở:** bộ đếm tiền đọc ra sao khi chơi; bong bóng thoại hiện đã bận cỡ nào; mỗi trò nghịch buồn cười tới đâu; khung ban ngày có hợp với sự gấp gáp của truyện không.
- **Cảm giác điều khiển:** thế tay báo đòn dễ đọc cỡ nào khi chuyển động; tầm trúng thật của jab (2,9 m là tính tay); cú giật ở tốc độ tối đa của xe có cảm thấy được qua lớp làm mượt lái không; mọi file thân có đủ ba clip đi ngang không và clip thư viện trông thế nào khi chuyển sang thân của game; tay nhân vật có thật buông ở hông khi ngắm súng lục không; độ nhạy 0,0022 trên chuột hay touchpad của bạn.
- **Nhiệm vụ:** số phút mỗi phần (tính từ mốc hạng, tốc độ ước lượng); mỗi kiểu thua cảm thấy ra sao; trận đầu khó cỡ nào với người thật; độ mệt của Ngày 7; các màn học chơi ra sao hôm nay.
- **Giao diện:** chấm ở mép radar dễ đọc cỡ nào; các chỗ có thể chồng nhau ở góc phải trên (cần một ảnh chụp); hình ở 16:10 và 21:9; thời gian tải thật; Windows xử lý đổi tên đè lên file đang mở thế nào; việc tự dịch chữ của Control (reviewer nói từ hiểu biết engine, chưa thử).
- **Âm thanh:** mọi tiếng nghe ra sao, riêng lẻ hay trong bản trộn; bộ hạn mức có "bơm" nghe được không; giọng blip có bị bài to nuốt không; độ to cảm nhận của nhạc (LUFS là mô hình) và các bài to bất thường có phải cố ý không; nội dung và điều khoản chính xác của các gói được nêu; danh sách "câm" đến từ tìm kiếm trong từng file chứ không lần theo mọi nơi gọi.
- **Màn học:** các màn trông ra sao cạnh cảnh truyện; năm phút của Màn 1 có thấy dài không; lỗi [S] xảy ra thường xuyên cỡ nào; `PlayerCombat` cần gì ở một cảnh màn học; tỉ lệ qua của Màn 2-6 và Extra với người thật ở Thường (chỉ Màn 1 có số của bot vụng).
- **Kỹ thuật:** thời gian khung hình, số lần vẽ và bộ nhớ video thật ở bất kỳ mức nào; bạn thấy cú giật 144 Hz rõ cỡ nào; việc dựng người đi đường có thật gây khựng khi chạy xe không; thời gian tải đi tự do khi có cửa sổ (chỉ có con số 3,0 giây một phần, không cửa sổ); bản xuất hôm nay có khởi động và chơi được trên máy sạch không; nguyên nhân crash khi thoát; repo GitHub có công khai không; điều khoản Mixamo hiện hành.
- **Game tham khảo:** các con số đánh dấu [memory] (phần thưởng Vigilante và Firefighter của Vice City, tượng ngọc và mức Face của Sleeping Dogs, số liệu từng màn của Hit & Run, vài số của Bully); lý do cụ thể khiến các game Việt lan truyền (báo chỉ nói do video và stream); các sự kiện hài và danh sách ứng viên BE6 trong đề xuất 2026-10-21 đã được làm tới đâu (ngoài phạm vi của reviewer này).

Những chỗ số liệu giữa các bản không khớp: đồng hồ Màn 1 (300 giây theo bản nhiệm vụ và giao diện, 294 giây ở Thường theo bản màn học); số chỗ đọc phím thô (37 + 43 + 27 chỗ trong 36 file theo cách đếm của bản cảm giác điều khiển, 302 chỗ trong 52 file theo bản giao diện).
