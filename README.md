# ParkingPay

记住常用停车场出场码。第一次扫码或相册选码绑定，以后打开 App 选车牌、点「去缴费」，跳转微信或支付宝完成付款。

## 使用

1. 添加并保存车牌
2. 第一次到公司 / 小区 / 商场出口：绑定停车场（扫出场码，或选以前拍的码）
3. 以后出场：打开 App → 选车牌 → 点对应停车场「去缴费」
4. 车牌会复制到剪贴板，缴费页若要填车牌可直接粘贴

缴费仍在微信或支付宝完成，App 不代收真钱，也不对接道闸。

## 构建安卓 APK

```bash
flutter pub get
flutter test
flutter build apk --release
```

产物：`build/app/outputs/flutter-apk/app-release.apk`

```bash
adb install -r build/app/outputs/flutter-apk/app-release.apk
```
