# Smart Glove Console 🧤

A premium Flutter-based mobile application designed to interface with an Arduino-based smart glove system via Bluetooth (HC-05). It processes real-time flex sensor data and triggers custom audio responses based on physical gestures.

![Smart Glove Mockup](https://raw.githubusercontent.com/placeholder-images/glove_ui.png) 
*(Example UI Preview: Dark mode with neon cyan accents and real-time circular gauges)*

## 🚀 Features

- **RFCOMM Bluetooth Serial:** Stable real-time connection using `flutter_bluetooth_serial_plus`.
- **Tri-Channel Monitoring:** Independent tracking of 3 flex sensors (e.g., Index, Middle, Ring fingers).
- **Custom Audio Triggers:** 
  - Select local audio files for each finger.
  - Independent threshold sliders (0-180°).
  - Low-latency, simultaneous audio playback.
- **Visual Feedback:** 
  - Real-time circular progress gauges.
  - Visual "Active" indicators with pulse animations.
- **Persistence:** Automatically saves your thresholds and custom audio paths.

## 🛠 Tech Stack

- **Framework:** Flutter (Android targeting)
- **State Management:** Provider
- **Bluetooth:** Flutter Bluetooth Serial Plus
- **Audio:** Audioplayers
- **Aesthetics:** Material 3 with Custom Dark Glassmorphism

## 📝 Setup Instructions

### 1. Arduino Side
To ensure reliable parsing, the Arduino should transmit sensor data as strings formatted as `S1,S2,S3\n`:

```cpp
void loop() {
  Serial.print(sensor1);
  Serial.print(",");
  Serial.print(sensor2);
  Serial.print(",");
  Serial.println(sensor3); // Vital newline
  delay(20);
}
```

### 2. Mobile App
1. **Pair Device:** Pair your HC-05 module in your Android Bluetooth settings before launching the app.
2. **Launch:** Run `flutter run` on your Android device.
3. **Connect:** Use the Bluetooth icon in the app dashboard to select your HC-05.
4. **Configure:** Set your desired activation thresholds and select custom sounds for each finger.

## ⚠️ Requirements

- **Platform:** Android (Bluetooth Classic is restricted on iOS for non-MFi devices).
- **Permissions:** Bluetooth, Location (for scanning), and Media/Storage (for audio selection).

---
*Developed with ❤️ as a Smart Glove interface.*
"# Mr_gloves" 
