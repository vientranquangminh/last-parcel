# Last Parcel Android closed test

The package for Google Play is `com.lastparcel.app.prod`. Firebase App Distribution uses the staging flavor and package `com.lastparcel.app.staging`. Use the signed APK from staging for the first smoke pass. Use a signed production AAB on the Play testing track to verify Google Play purchases and Play Integrity with the production package.

## Store listing draft

| Locale | Title | Short description |
|---|---|---|
| en-US | Last Parcel | Plan cozy delivery routes, beat deadlines, and build your courier fleet. |
| vi | Last Parcel | Lập tuyến giao hàng, giao đúng hẹn và mở rộng đội xe của bạn. |

### English full description

Start with a bicycle and turn a day's deliveries into a growing courier business. Pick the parcels you can carry, set the order of stops, and check the route before dispatching. Roadworks, slow traffic and rough streets change the choices you make each day.

Use earnings to unlock vehicles and upgrade your fleet. Reach the commercial and industrial districts as you make more on-time deliveries. Play through the 30-day campaign and keep taking orders in endless mode.

Play offline as a guest. A verified email account can back up progress and restore it on another device. Optional rewarded videos offer an extra contract or a second payout, and optional purchases add cosmetics.

### Mô tả tiếng Việt

Bắt đầu với một chiếc xe đạp và phát triển đội giao hàng qua từng ngày. Chọn số kiện vừa sức chở, sắp thứ tự các điểm giao rồi xem trước tuyến đường. Đường thi công, ùn tắc và mặt đường xấu khiến mỗi ngày có những lựa chọn khác nhau.

Dùng tiền giao hàng để mua và nâng cấp xe. Giao nhiều đơn đúng hạn để mở khu thương mại và khu công nghiệp. Hoàn thành chiến dịch 30 ngày rồi tiếp tục giao hàng trong chế độ vô tận.

Bạn có thể chơi offline dưới dạng khách. Tài khoản email đã xác minh có thể sao lưu và khôi phục tiến trình trên thiết bị khác. Quảng cáo tự nguyện có thể thêm đơn VIP hoặc nhân đôi lợi nhuận, và các gói mua trong game dùng để trang trí.

Review the working title in Google Play and the relevant trademark registers before publication. Use `store-icon.png` and `feature-graphic.png` from this folder. Capture screenshots from a signed build showing planning, a route in progress, results, and the garage.

## Device checks

| Flow | Evidence to record |
|---|---|
| Offline and app kill | A fresh guest can play in airplane mode. Kill and reopen while planning, while a courier is moving, and on the summary. Verify selected parcels, vehicles and the exact balance after every reopen. |
| Planning | Check one small phone and one tall phone. Verify map taps, marker labels, late indicators, closed routes, tutorial skip, and large text. |
| Account and backup | On two devices, verify create, email verification, password reset, manual backup, restore and the 15-minute automatic interval. Make competing edits and verify both conflict choices. Sign out and verify guest isolation. |
| Deletion | Reauthenticate and delete a disposable account. Verify cloud save, identity and on-device account checkpoint are gone. Interrupt the process after removing the cloud save and confirm retry can finish it. |
| Purchases | Use a license tester, the two non-consumables, and a Play-installed build. Check purchase, cancellation, pending, restore, refund and switching between a guest and two accounts. |
| Ads and diagnostics | Use AdMob test IDs. Verify UMP privacy choices, no-fill, early dismissal and earned rewards. Reopen the game and confirm each reward was credited once. Toggle diagnostics and check only opted-in test events and crashes. |

## Before moving from closed test to release

- Confirm Play Console production access for the developer account, closed-test requirements, pricing, territories, content rating, Ads declaration, Data Safety, and the target API and native library requirements shown in the console.
- Publish the privacy policy and the public account-deletion request page using the developer's verified support contact. The in-app deletion flow is under **Backup account**. The public page needs a support route for players who can no longer open the app.
- Enable Firebase Email/Password, provision Firestore, deploy `firestore.rules` with schema 2 support, and verify two devices on the signed build. Register Play Integrity for the production app and inspect App Check metrics before enforcing it.
- Configure live RevenueCat products, transfer behavior, AdMob placements and consent messaging. Review data disclosure with the final SDK settings. Set up `app-ads.txt` for the live AdMob account when applicable.
- Record results from early testers and review save/restore, crash-free sessions, tutorial completion and retention before a wider rollout.

[Google Play closed testing requirements](https://support.google.com/googleplay/android-developer/answer/14151465) · [Google Play account deletion requirements](https://support.google.com/googleplay/android-developer/answer/13327111)
