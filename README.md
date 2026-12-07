# 手部姿态捕捉

用电脑摄像头跟踪一只手，将 MediaPipe 的 21 个关键点映射为腕部和 15 个指节的局部四元数，在 Qt Quick 3D 中驱动顶点蒙皮。

## Windows 双手串口看板

在 Qt Creator 选择 Qt 6.12.1 MinGW 64-bit Kit，编译运行后进入双手看板。默认左手 COM11、右手 COM15，通信参数为 921600、8N1。可编辑串口号。如果 EspCollector 或串口监视器已打开端口，先关闭它，再点击「连接双手」。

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

安卓版适用于 Android 9（API 28）及以上的 ARM64 手机。打开应用，点击 **启动摄像头** 并授权。支持前后摄像头切换和镜像预览，竖屏时摄像头和 3D 模型上下排列。MediaPipe 和手部模型随 APK 打包，识别在手机上运行。

重建时，在 POSIX 或 Windows 环境配置 JDK、Android SDK 和与 Qt 版本匹配的 NDK，再用 Qt Creator 的 **Qt 6.12.1 for Android arm64-v8a** Kit 构建。该 Kit 使用 JDK 17、SDK Platform 37、Build Tools 37.0.0 和 NDK 30.0.16248370。命令行也可以用 Android Kit 的 `qt-cmake` 配置，然后构建 `apk` 目标。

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
