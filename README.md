# 手部姿态捕捉

用电脑摄像头跟踪一只手，将 MediaPipe 的 21 个关键点映射为腕部和 15 个指节的局部四元数，在 Qt Quick 3D 中驱动顶点蒙皮。

## Windows 双手串口看板

在 Qt Creator 选择 Qt 6.12.1 MinGW 64-bit Kit，编译运行后进入双手看板。默认左手 COM15、右手 COM11，通信参数为 921600、8N1。可编辑串口号。已有安装若保存过端口，请在看板上改为新的端口映射。如果 EspCollector 或串口监视器已打开端口，先关闭它，再点击「连接双手」。

1. 等待 IMU 状态更新。绿色或紫色表示固件报告有效。出现「时钟未同步」时，先确认两只手套已联网并且在同一个 Wi-Fi 信道。当前固件在同步失败时仍会输出健康日志，但会暂停输出姿态帧。
2. 将手套平放，手背朝上，指尖朝向屏幕，伸直手指。点击「张手归零」并保持静止约三秒。接着保持手指与手掌伸直，绕手腕抬高指尖约 45°，点击「抬指对齐」，再保持静止约三秒。放回平面后，先单独弯食指，再伸直手指转动手腕，核对近中节转动和四指末节联动。
3. 「开始采集」或默认 F2 向左手发送固件的 `record` 命令，左手负责通知右手。停录后由现有服务器识别，两手共用一句结果。「记录与分析」按会话保留识别结果和固件上传回报。

左右手的 IMU0、IMU1 分别驱动拇指末节、近节，IMU10 驱动手背。IMU2/3、4/5、6/7、8/9 每组依次驱动一根手指的中节、近节。左手四组依次是小指、无名指、中指、食指，右手依次是食指、中指、无名指、小指。

串口提供原始计数，软件使用陀螺仪与重力估计姿态。张手归零用重力确定各通道的倾斜。抬指对齐从第二个静止姿势估计各通道绕重力轴的安装角。四指中间关节的显示限制在局部屈伸轴，末节按 Blender 对应的系数联动。磁力计有效位可从固件接收，当前融合未使用磁场校正航向，长时间使用可能漂移。

「实时读数」中的「校准陀螺仪」与「张手归零」使用同一段静止采样。校正后的角速度为换算后的原读数减去各轴静止平均值，瞬时读数仍会有噪声。数据不足或波动过大的通道会列出编号并保留先前校准。校准在桌面端生效，重新连接后需再做一次。

配网状态来自串口上观察到的 BluFi 和 Wi-Fi 事件，已经联网时可能要等下一条状态日志才能看到更新。时延页面显示固件实际记录的阶段耗时和本地规则分析。串口到达抖动表示接收间隔的波动，单向时延还需要设备与电脑对时。

## 摄像头模式

1. 在 Qt Creator 中打开 `CMakeLists.txt`。本项目使用 Qt 6.12.1 MinGW 64-bit 验证构建，CMake 要求 Qt 6.10 或更新版本，并使用 Quick、Quick Controls、Quick 3D 和 Multimedia。
2. Windows 在 Qt Creator 的运行参数里填写 `--camera` 后运行。右侧的 **弯曲** 和 **旋转** 滑块可以直接测试蒙皮。
3. 点击 **启动摄像头**。如果 Windows 提示权限，请允许桌面应用访问摄像头。把一只手放入画面，左侧会叠加关键点，右侧会跟随手腕和手指转动。**镜像** 同时影响预览、关键点和 3D 模型的朝向。

若在新电脑上安装，或需要重建识别环境，在项目根目录运行以下 PowerShell 命令。识别模型已放在 `tracking/hand_landmarker.task`，CMake 会将它和 Python 脚本复制到程序旁的 `tracking` 目录。

```powershell
python -m venv .venv
.\.venv\Scripts\python.exe -m pip install -r tracking\requirements.txt
```

项目默认寻找程序目录或源码目录下的 `.venv`，也可以通过环境变量 `HAND_TRACKER_PYTHON` 指向已安装依赖的 Python 可执行文件。

## 安卓版

安卓版适用于 Android 9（API 28）及以上的 ARM64 手机。底部提供「采集分析」「设备」「设置」。手机热点接收左右手各 11 路 IMU，与 Windows 版共用姿态融合和骨骼绑定。

| 文件 | 职责 |
| --- | --- |
| `GloveAndroid.qml`、`CapturePage.qml` | 页面导航、云端状态、词语及句子结果、最近十句 |
| `DevicePage.qml`、`ProvisionPanel.qml` | 双手 3D 预览、传感器详情、校准、折叠式 BluFi 配网 |
| `Hand3DView.qml`、`GloveScene.qml` | 单指旋转、双指缩放和平移、光照及逐骨骼局部旋转 |
| `ControlPanel.qml`、`MobileButton.qml` | 通信开关、模型选择、背景色、视角和版本 |
| `glovewifi.cpp`、`gloveport.cpp` | UDP 配帧、云端结果接收、更新检查；原始 IMU 融合输出 QQuaternion |
| `gloveprovisioning.cpp`、`android/src/org/example/handpose/GloveProvisioning.java` | BluFi 调用和 Android Keystore 加密密码 |

若另一块设备直接输出四元数，可在 C++ 的 `GlovePort::rotations()` 对接，保持每手索引 0–10 和现有绑定一致。Qt 构造顺序为 `QQuaternion(w, x, y, z)`。输入应转换到应用使用的参考姿态、安装方向及坐标系。当前内置手模使用 Balsam 预处理生成的 QML、Skin 和 mesh。预览任意 GLB 可用 `QtQuick3D.AssetUtils.RuntimeLoader`，可驱动模型仍需验证关节能按名称访问、局部轴一致和蒙皮绑定正确。

更新检查先查询 Gitee 发行版 `yy_cx/glove_recognise_app`，失败时再查 GitHub `yyyyxiaoxin/glove_app`，并使用返回的 `browser_download_url` 下载。发布时增加 CMake 的 `glove_android_version` 和 `glove_android_version_code`，用相同签名和包名打包，把 APK 以 `GloveWifi-Android-arm64.apk` 上传到两边的 `v<版本>` 发行版（Gitee 附件单文件上限约 100 MB）。检测到新版会提示下载，Android 在浏览器下载后仍需用户确认安装。原始 1.0 需手动升级一次。持续分发时应保管长期签名密钥。`origin` 的 push 地址同时指向 GitHub 和 Gitee，`git push origin` 会推送到两边。

### 手机和手套的操作顺序

1. 给两只手套刷入带 [Wi-Fi 预览补丁](firmware/wifi-preview/install.ps1) 的对应固件。手机开启蓝牙和 **2.4 GHz 个人热点**，热点选择 WPA2 或兼容模式。
2. 打开「设备」页，在「蓝牙配网」点击左手或右手扫描并授权。选中 Wi-Fi 后输入密码，可勾选加密保存。同机热点如未出现，可手动输入名称。已经连上热点的手套可跳过配网。Android 9–11 扫描 BLE 时可能还需要开启系统定位。
3. 「热点数据」会显示收到数据的手套 IP，以及已经匹配的左右手帧数。两只手使用共用的 20 ms 采样时隙，任一手的帧缺失时，应用跳过这一对。
4. 对左右手分别执行「张手归零」和「抬指对齐」。姿态校准只在本次接收会话内生效。

### 固件补丁

补丁针对 `model_dataupload` 提交 `6ea2b8dea64c99a360b93f508bbd49543d53b0ab`。在应用项目根目录运行以下命令，目标目录是自己的固件检出目录。固件继续使用该项目的本地 `main/test_config.h`。 [固件版本](https://github.com/yyyyxiaoxin/model_dataupload/commit/6ea2b8dea64c99a360b93f508bbd49543d53b0ab)

```powershell
.\firmware\wifi-preview\install.ps1 -FirmwareRoot 'E:\path\to\model_dataupload'
```

然后在 **ESP-IDF 6.1** 终端进入固件根目录，分别编译和烧录。下面的端口是本项目使用的左、右手端口。

```powershell
.\build_flash.ps1 -Hand left -Port COM15
.\build_flash.ps1 -Hand right -Port COM11
```

每只手套把单帧 GIM1 UDP 包发到 DHCP 提供的网关 IP，端口为 `48150`。发送在独立任务中执行，队列满时只保留最新的帧。APP 按 GIM1 的左右标记和 `scheduled_us` 配对，UDP 预览用于本机热点内实时渲染。它与现有的 ESP-NOW 同步、串口调试及 HTTPS 采集上传并行运行。 [后端 GIM1 解析版本](https://github.com/yyyyxiaoxin/model_dataupload_backend/commit/d7d02a4656634b9049d58194ce4a5f46f8996ffb)

1.2 起，左手固件将云端就绪状态、采集进度、失败码、句子和结束采集到收到句子的耗时，通过同端口的 `GCL1` 消息发给手机。采集用左手 GPIO4，GPIO5 也可操作。左手须重新烧录。

1.2.1 起，「设备 → 按键操作与映射」可开始或终止采集，并修改左手 GPIO4/5/6 的动作。默认 GPIO4 和 GPIO5 控制采集，GPIO6 停用。映射保存在左手 NVS。选择「模式键（预留）」会记录 GPIO 和按键次数，供后续接入模式切换。手机从热点接口向左手 UDP 48151 发送命令，左手确认后才刷新状态。右手可继续使用现有预览固件。

如需词语和逐词置信度，在对应后端检出目录应用补丁，并按原部署流程重启后端。置信度来自模型所选分段的 `avg_conf`。句子没有独立置信度字段。

```powershell
python firmware/wifi-preview/extend_backend.py 'E:\path\to\model_dataupload_backend'
```

配网代码通过官方 Android BluFi 客户端扫描 `BLUFI-Left` 或 `BLUFI-Right`，协商安全模式后写入热点配置，以手套报告成功接入热点为完成条件。 [BluFi 文档](https://documentation.espressif.com/esp-idf/zh_CN/latest/esp32/api-guides/ble/blufi.html) · [官方库及许可证](android/third_party/espblufi/README.md)

### 构建 APK

在 Qt Creator 配置 JDK、Android SDK 和与 Qt 版本匹配的 NDK，再用 **Qt 6.12.1 for Android arm64-v8a** Kit 构建。该 Kit 使用 JDK 17、SDK Platform 37、Build Tools 37.0.0 和 NDK 30.0.16248370。命令行也可以用 Android Kit 的 `qt-cmake` 配置，然后构建 `apk` 目标。

```powershell
# 将路径替换为本机的 Qt、JDK 和 Android SDK 路径
$env:JAVA_HOME = 'C:\path\to\jdk-17'
$sdk = 'C:/path/to/Android/Sdk'
$qt = 'C:/Qt/6.12.1'
& "$qt/android_arm64_v8a/bin/qt-cmake.bat" -S . -B build/android-arm64 -G Ninja `
    "-DQT_HOST_PATH=$qt/mingw_64" "-DANDROID_SDK_ROOT=$sdk" `
    "-DANDROID_NDK_ROOT=$sdk/ndk/30.0.16248370" -DCMAKE_BUILD_TYPE=Debug
cmake --build build/android-arm64 --target apk
```

构建好的 APK 可以传到手机打开安装，也可以在开启 USB 调试后用 `adb install -r <APK 路径>` 安装。

## 导入和驱动模型

`importedcontent/DemoHand.glb` 包含演示用手部网格、关节层级、逆绑定矩阵和顶点权重。可通过 Qt 的 Balsam 重新导出 QML 和网格。若修改了演示模型的生成脚本，先运行第一条命令。

```powershell
python tools/make_hand_glb.py
balsam -o importedcontent importedcontent/DemoHand.glb
```

当前 Qt 版本的 Balsam 将该 GLB 导出为 `Skin` 和一组由 `Skin.joints` 引用的 `Node`。`HandRig.qml` 按 `objectName` 找到 `Wrist` 以及从 `Thumb1` 到 `Little3` 的指节，再写入各节点的 `rotation`。换成其他手部模型时，需要根据它的关节名、静止姿态、骨骼局部轴和拇指侧调整映射。

摄像头模式根据单目图像估计关节方向，手指被遮挡时可能出现抖动或丢失，绕指骨轴的扭转也无法由相邻两个关键点唯一确定。以后接入 IMU 时，可以复用 `rotation` 接口。若 IMU 提供的是世界坐标下的四元数，需要先应用安装姿态和参考坐标系标定，再换算成相对于父骨骼的局部旋转。QML 的四元数构造顺序为 `Qt.quaternion(w, x, y, z)`。

识别模型来自 MediaPipe Hand Landmarker 的官方模型。 [模型说明](https://ai.google.dev/edge/mediapipe/solutions/vision/hand_landmarker) · [模型文件](https://storage.googleapis.com/mediapipe-models/hand_landmarker/hand_landmarker/float16/latest/hand_landmarker.task)

## 手套电量

设备页通过 UDP 48150 接收每秒一包的 GBV1 电压数据，按来源 IP、左右手和 GIM1 会话匹配。断开姿态流或电量包超过 4 秒未更新时隐藏旧读数。百分比按单节锂电池静置电压估算，充电和负载会影响结果。超过 4.20 V 时提示电压偏高，请核实电芯端电压。
