# ParkingPay

本地模拟停车缴费。打开 App，选车牌查费，演示钱包支付后给出 15 分钟出场凭证。不连接真实停车场，不扣真钱。

## 演示账号

- `京A88888`：万达广场在场，冷启动立刻查询为 ¥12.00
- `沪B12345`：不在场

## 构建安卓 APK

```bash
flutter pub get
flutter test
flutter build apk --release
```

产物：`build/app/outputs/flutter-apk/app-release.apk`

传到手机后直接安装，或：

```bash
adb install -r build/app/outputs/flutter-apk/app-release.apk
```

## 手工验收

1. 打开可见两辆演示车牌
2. 查京A88888，金额 ¥12.00
3. 支付后出现 15 分钟凭证
4. 马上再查不重复扣款
5. 查沪B12345 提示未查询到在场记录
6. 能添加自己的车牌
