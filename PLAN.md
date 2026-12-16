# PLAN.md — Scam Object Detection (scaim_project)

Status: **Phase 1 (Audit) complete — Phase 2 ke liye approval ka intezar hai.**
Is phase mein koi code change nahi hua (sirf yeh file add hui).

---

## 1. Project ka khulasa

| Cheez | Detail |
|---|---|
| Framework | Flutter (Dart), Android primary. iOS/Linux folders bhi hain |
| Flutter/Dart (is PC par) | Flutter 3.44.2, Dart 3.12.2, JDK 17, Android SDK 36.1 |
| State / navigation | GetX (`get ^4.6.5`) |
| Auth | Firebase Auth (email+password) + Google Sign-In. Firebase project `sciamlogin` |
| Detection | `tflite ^1.1.2` plugin (resolved 1.1.2), purana TFLite wrapper, 2019-era |
| Camera | `camera 0.10.0+4` (image stream, YUV420 frames) |
| Gallery | `image_picker 0.8.6`, `file_picker 5.2.3` |
| Share / links | `flutter_share`, `share_extend`, `url_launcher`, `screenshot` |

### Screens / flow
Splash (3s timer) → Getstarted → SelectLoginOrSignUp → Login / SignUp → `UploadHomePage` (2uploadfile) →
- **Camera detect**: `CameraHomePage` → model choose (SSD / Tiny YOLOv2 / MobileNet / PoseNet) → live camera + `BndBox`
- **Gallery detect**: `GallaryDetailspage` (file_picker + YouTube links) aur `identificationFromGallary` (image_picker + boxes)
- `description` page: share, Google/YouTube links, logout

### Models aur classes
| Model | File | Size | Classes |
|---|---|---|---|
| SSD MobileNet v1 (COCO) | `ssd_mobilenet.tflite` | 4.2 MB | COCO 80 classes (91 index slots, 11 khali `???`). Input 300x300 |
| Tiny YOLOv2 | `yolov2_tiny.tflite` | 44.9 MB | 80 classes (COCO list) |
| MobileNet v1 224 | `mobilenet_v1_1.0_224.tflite` | 16.9 MB | ImageNet 1000 **classification** (detection nahi, box nahi deta) |
| PoseNet | `posenet_mv1_075...tflite` | 5.0 MB | Pose keypoints (object detection nahi) |

Supported detection classes (COCO): person, bicycle, car, motorcycle, airplane, bus, train, truck, boat, traffic light,
fire hydrant, stop sign, parking meter, bench, bird, cat, dog, horse, sheep, cow, elephant, bear, zebra, giraffe,
backpack, umbrella, handbag, tie, suitcase, frisbee, skis, snowboard, sports ball, kite, baseball bat, baseball glove,
skateboard, surfboard, tennis racket, bottle, wine glass, cup, fork, knife, spoon, bowl, banana, apple, sandwich, orange,
broccoli, carrot, hot dog, pizza, donut, cake, chair, couch, potted plant, bed, dining table, toilet, tv, laptop, mouse,
remote, keyboard, cell phone, microwave, oven, toaster, sink, refrigerator, book, clock, vase, scissors, teddy bear,
hair drier, toothbrush.

> Note: app ka naam "Scam" hai, lekin model sirf aam COCO objects pehchanta hai. Koi "scam"-specific class
> (jaise fake currency, ID card, ATM skimmer) model mein **nahi** hai. Agar yeh chahiye to Phase 3 mein training plan banega.

### Run kaise karte hain (abhi ka tareeqa)
`flutter pub get` → Android device/emulator → `flutter run`. **Lekin abhi build fail hota hai** (neeche Bug B1).
Camera real device par hi test hoga.

---

## 2. Build / run ka natija (maine chalaya)

- `flutter pub get`: chalta hai (scratch copy par), lekin warnings: `file_picker` ke linux/macos/windows plugin errors, aur 2 security advisories (GHSA-9v85-q87q-g4vg, GHSA-r285-q736-9v95) — kaun si package ki hain, Phase 2 mein `pub` se confirm karunga.
- `flutter analyze`: 0 errors, lekin ~25 warnings (unused imports, `must_be_immutable`, null comparisons). `flutter_lints` dev dependency galat jagah likhi hai (pubspec mein `flutter_icons:` ke andar), isliye `analysis_options.yaml` ka include fail.
- `flutter build apk --debug`: **FAIL** —
  `You are applying Flutter's app_plugin_loader Gradle plugin imperatively using the apply script method, which is not possible anymore.`
  (`android/app/build.gradle`). Flutter ne `build.gradle`/`gradle.properties` auto-upgrade ki koshish bhi ki.
- `flutter doctor`: Android licenses accept nahi hue; Visual Studio nahi hai (sirf Windows desktop ke liye, zaroori nahi).
- Real device/emulator se app run **nahi** ki gayi, to runtime bugs neeche code-reading se hain; "likely" likha hai jahan chala kar confirm nahi kiya.
- `test_images/` folder **maujood nahi hai** (na test/ folder). Baseline ke liye mujhe aapse images chahiye (Phase 3).

---

## 3. Bugs, root cause, file

### A. Build blockers
| # | Masla | Root cause | File |
|---|---|---|---|
| B1 | Android build fail | Purana imperative Gradle setup (AGP 7.1.2, Gradle 7.4, Kotlin 1.6.10, `apply from flutter.gradle`) naye Flutter 3.44 ke saath incompatible | `android/build.gradle`, `android/app/build.gradle`, `android/settings.gradle`, `gradle-wrapper.properties` |
| B2 | `tflite` plugin purana/unmaintained | v1.1.2 (2020); naye AGP/Kotlin/NDK par namespace error aane ka khatra, Android 14+ par issues, EXIF/threading control nahi | `pubspec.yaml` |
| B3 | `pubspec` ka structure galat | `flutter_lints` `flutter_icons:` section ke andar; `camera:` ka version khali | `pubspec.yaml` |
| B4 | Assets duplicate (~116 MB) | SSD aur YOLO dono models do folders mein bilkul same (md5 same) | `assets/tflite/`, `assets/camera/`, `pubspec.yaml` |
| B5 | Git mein build artifacts | `.gitignore` hai hi nahi, 329 `.dart_tool` files, `.idea`, `local.properties`-type files commit hain | repo root |

### B. Detection bugs (aapki problems 1 aur 2)
| # | Masla | Root cause | File |
|---|---|---|---|
| D1 | **Gallery boxes galat jagah** | `factorY = _imageHeight / _imageHeight * screen.width` — yani hamesha `screen.width`. Sahi formula image ki displayed height hai (`screen.width * h / w`). Y-axis hamesha stretch hota hai | `lib/tflite_pages/gallarydetect.dart:89` |
| D2 | Gallery detection kabhi kabhi hoti hi nahi | `predictImage` model call ko `await` nahi karta, aur image size listener alag se chalta hai; boxes tab render hote hain jab size null → `[]`. Race condition. `_busy` bhi inference ke baad nahi, pehle hi false | `gallarydetect.dart:47-68` |
| D3 | Image pick cancel par crash | `value!.path` jab user cancel kare to null | `gallarydetect.dart:34-36` |
| D4 | Har class ka sirf 1 object | `numResultsPerClass: 1` — 3 kursiyan ho to sirf 1 milti hai | `gallarydetect.dart:77,115`, `camera.dart:94` |
| D5 | Threshold andaza hai | SSD default 0.1 (gallery) vs 0.4 (camera); YOLO 0.3 vs 0.2. Koi test-based tuning nahi | `gallarydetect.dart`, `camera.dart:95` |
| D6 | Gallery YOLO labels bilkul galat | `assets/tflite/yolov2_tiny.txt` mein 2098 lines hain jo "arm, nose, leg, foot..." se shuru hoti hain (ImageNet jaisi list), COCO nahi. Class 0 "person" ki jagah "arm" dikhega. (Gallery screen par model switch ka UI nahi, to abhi dead code, par agar activate ho to labels ghalat) | `assets/tflite/yolov2_tiny.txt` |
| D7 | Gallery SSD label file bhi kharab | `assets/tflite/ssd_mobilenet.txt` 1100 lines: pehli 91 COCO, baqi bekar ImageNet words. Chal jata hai magar saaf karna chahiye | `assets/tflite/ssd_mobilenet.txt` |
| D8 | Camera YOLO labels VOC/COCO mix | `motorbike, aeroplane, sofa, pottedplant, diningtable, tvmonitor` — VOC naam, COCO model mein | `assets/camera/yolov2_tiny.txt` |
| D9 | Chhote objects miss | SSD input sirf 300x300, YOLO 416x416; `ResolutionPreset.high` frame seedha resize hota hai bina tiling ke. Model hi chhote objects par kamzor (SSD MobileNet v1 old) | `camera.dart:39`, model files |
| D10 | Camera labels galat / boxes khiske hue | (a) Frame ka rotation bhi nahi sambhala (sensor orientation) (b) BndBox mein portrait assume hai (`max/min` swap) (c) SSD ke liye `imageMean 127.5/std 127.5` theek hai, lekin MobileNet/PoseNet ke liye plugin ke default values (likely) | `camera.dart:47-105`, `bndbox.dart:30-56`, `home.dart:211-217` |
| D11 | Camera inference main (UI) isolate se | `startImageStream` callback main isolate par; plugin bhi per-frame YUV→RGB conversion native thread par karta hai magar frame copy bar bar UI thread par. `setState` har frame par. Koi smoothing/tracking nahi → boxes jhilmilate hain | `camera.dart`, `home.dart:73-79` |
| D12 | MobileNet / PoseNet "detection" nahi | MobileNet sirf top-2 classification text deta hai (box nahi), PoseNet keypoints. User ko "object detection" ke naam par yeh milte hain. **Labels galat lagne ki ek wajah** | `home.dart:174-192`, `camera.dart:53-84` |
| D13 | Model reload race | `onSelect` `loadModel()` ko await nahi karta, camera foran start ho jata hai → model load hone se pehle frames bhejne par exception | `home.dart:66-71` |
| D14 | EXIF rotation (likely) | Plugin file path se native decode karta hai; phone ki photos jin mein EXIF rotation hai, rotate hokar nahi aati → detection sideways image par. Phase 3 mein test se confirm karunga | `gallarydetect.dart` |
| D15 | Camera controller null/late issues | `late CameraController controller` agar cameras khali ho to `dispose()`/`build()` par `LateInitializationError`. `main()` mein `availableCameras()` permission ya camera na ho to app start par crash | `camera.dart:27,114,120`, `main.dart:12` |
| D16 | Koi "kuch nahi mila" message nahi | Khali list par bas kuch dikhta nahi | `gallarydetect.dart`, `bndbox.dart` |

### C. Login / features bugs (problem 4)
| # | Masla | Root cause | File |
|---|---|---|---|
| L1 | **Login aur Signup ek hi controller fields share karte hain** | Login "Username" field `controller.signupemail` use karta hai, password `signuppassword`; `Get.put(Controllerstate())` — ek hi instance. Signup se wapas aao to purana text bhara milta hai | `login.dart:91,99`, `signup.dart:98,106` |
| L2 | Errors user ko nahi dikhte | `.onError` sirf `print()` karta hai. Galat password par kuch nahi hota, button dabake lagta hai app hang hai | `login.dart:121-123`, `signup.dart:128-130` |
| L3 | Validation bilkul nahi | Khali email, kamzor password, email format — kuch check nahi | `login.dart`, `signup.dart` |
| L4 | Signup ka First Name save nahi hota | Field hai, par kahin use nahi hota (displayName set nahi) | `signup.dart:87-90` |
| L5 | Forgot password feature **hai hi nahi** | UI mein button/flow maujood nahi | — |
| L6 | Logged-in rehna kaam nahi karta | Splash seedha Getstarted par jata hai, `authStateChanges()` check nahi hota; har baar login karna padta hai | `splashcontroller.dart:28`, `main.dart` |
| L7 | Google Sign-In crash/silent fail | `catch` mein `on FirebaseServices` likha hai (galat type, FirebaseAuthException hona chahiye) → asal exception catch nahi hoti, app crash; cancel par bhi UI aage chala jata hai. `google_sign_in 5.x` ab purana (7.x latest, API badli) | `services.dart:22`, `login.dart:157-159`, `signup.dart:188-192` |
| L8 | Logout sirf `FirebaseAuth.signOut()` | Google session saaf nahi hota; `Get.to` (back stack bacha rehta hai, back dabane par logged-out user andar aa sakta hai) | `home.dart:130`, `2uploadfile.dart:66`, `description.dart:112` |
| L9 | Controllers dispose nahi hote | `TextEditingController` kabhi dispose nahi, `Get.put` har build par | `controller.dart` |
| L10 | "Back" button par splash wapas | `Get.to` use hota hai `Get.off` ki jagah, `WillPopScope` deprecated | `splashcontroller.dart:28` |
| L11 | Camera permission manifest mein nahi | `AndroidManifest.xml` mein `CAMERA` permission hi nahi, aur runtime permission-denied handling nahi | `AndroidManifest.xml`, `camera.dart` |
| L12 | `INTERNET` permission sirf debug/profile manifests mein | Release APK mein Firebase login/YouTube links network nahi kar sakte (**release mein login pura fail hoga**) | `android/app/src/main/AndroidManifest.xml` |
| L13 | Share button | "Share" ek fixed text share karta hai, detection result nahi; `shareFile` / screenshot functions defined par kahin use nahi / galat path | `description.dart:26-70, 156-172` |
| L14 | `launch`/`canLaunch` deprecated | `url_launcher` 6.1 API; naye mein `launchUrl`. Android 11+ par `<queries>` manifest mein chahiye | `description.dart:182-195`, `gallarydetails.dart:397` |
| L15 | **`GallaryDetailspage` fake/hard-coded "detection" hai** | `file_picker` se image chun kar sirf `pickedFile.name == "banyan_tree.png"`, `"christ.png"`, `"eiffel.png"`... (~28 file names) se match karta hai aur har ke liye fixed description + YouTube link dikhata hai. **Model bilkul use nahi hota**; koi aur naam ki image par "No Data Found". Yeh aapke rule "never fake or hardcode results" ke khilaf hai, aur gallery "detection" ke na chalne ki ek badi wajah hai (UploadHomePage ka Gallery button isi page par jata hai, `identificationFromGallary` par nahi) | `gallarydetails.dart:62-340`, `2uploadfile.dart:115` |
| L16 | Asli gallery detector (`identificationFromGallary`) kisi button se juda nahi | Is class ko koi screen navigate nahi karti (unused import `2uploadfile.dart:12`); sirf `GallaryDetailspage` dikhta hai | `2uploadfile.dart` |

### D. Security issues
| # | Masla | Detail | File |
|---|---|---|---|
| S1 | `google-services.json` repo mein commit hai | Firebase API key `AIza...` aur OAuth client IDs. Firebase client keys public hone ke liye bane hain, lekin **key par restrictions (package + SHA-1) aur Firebase App Check/Auth rules** lagana zaroori hai, aur isko public repo mein na rakhein | `android/app/google-services.json` |
| S2 | Debug signing se release | `signingConfig signingConfigs.debug` — release build debug key se sign hota hai (Play Store ke liye na-qabil-e-qubool) | `android/app/build.gradle` |
| S3 | Package id `com.example.*` | Placeholder id; Google Sign-In ka `certificate_hash` debug SHA-1 se bandha hai, release ke liye kaam nahi karega | `build.gradle`, `google-services.json` |
| S4 | Dependency advisories | `pub get` ne 2 advisories report ki; 84 packages ke naye versions. `js`, `path_provider_macos` discontinued. `firebase_auth 4.2.0` bahut purana | `pubspec.lock` |
| S5 | Plain-text passwords | **Code mein plain-text storage nahi hai** (Firebase handle karta hai) — theek. Magar password rules/rate-limit messages nahi | — |
| S6 | `.idea/workspace.xml`, `.dart_tool` repo mein | Local machine paths/info leak | repo root |
| S7 | `print()` mein error details | Production mein auth errors console mein | `login.dart`, `signup.dart` |

### E. UI problems (problem 3)
Har screen par `MediaQuery.height * 0.0x` hard-coded sizes (chhoti/badi screen par overflow), `Container` ke upar `Stack` hack
se button card ke upar float karta hai, "____ OR ____" text underscores se, mixed colors (`Colors.blue.shade400` gradients),
koi theme/dark mode nahi, koi loading/empty/error state nahi, class names `description`, `identificationFromGallary` (lower-case/typo),
folder `reusabsle` (typo), `Controllerstate` ek hi god-controller.

---

## 4. Phased plan (approval ke baad, ek ek phase)

### Phase 2 — Make it run
1. `.gitignore` banana, build artifacts (`.dart_tool`, `.idea`, `build`, `local.properties`) git se hatana; **pehle original state ka commit** (ab maujood `b14e4a2 first commit` ke baad ke pending changes alag commit mein). Branch: `modernize`.
2. Android Gradle ko naye declarative `plugins {}` setup par migrate karna (settings.gradle + build.gradle), AGP/Gradle/Kotlin/compileSdk update, `INTERNET`, `CAMERA` permissions, namespace.
3. Dependencies update: firebase_core/auth, google_sign_in, camera, image_picker, url_launcher, path_provider, get, file_picker, screenshot etc.; `tflite` ko Phase 3 ke faisle tak replace-ready rakhna (agar naye AGP par build na ho to `tflite_flutter` par jaana pehle hi zaroori hoga — aap ko batata hoon).
4. Duplicate assets ek folder mein.
5. Sab warnings/errors fix, `flutter analyze` clean, debug APK build **aur emulator/device par run**.
6. Test: build pass, app launch, splash→login screen tak.
7. Commit + PLAN.md update.

**Mujhe aap se chahiye:** Android device ya emulator (USB debugging), `flutter doctor --android-licenses` accept karna (main kar sakta hoon agar aap ijazat dein).

### Phase 3 — Detection
1. `test_images/` mein aap ki images (kam az kam 20–30: gallery wali jo galat detect hoti hain, chhote objects, rotated phone photos). Filenames "rough labels" hongi; jo unclear ho woh main aap se confirm karunga.
2. **Baseline**: maujooda SSD/YOLO ko in images par chala kar per-image result table (kya mila / kya miss / galat label) — Phase 3 ke shuru mein, kuch badalne se pehle.
3. Gallery pipeline fix: EXIF rotation, RGB/BGR, resize/letterbox, normalization, label mapping, box scaling (D1–D8, D14).
4. Model comparison (accuracy/speed/device/license): candidates — EfficientDet-Lite0–2 (Apache-2.0, TFLite), YOLOv8n/YOLO11n (**AGPL-3.0**, commercial use par license masla), YOLOX / RT-DETR / SSDLite MobileNetV3 (Apache-2.0). Recommendation aap ko likh kar dunga, **switch se pehle aap se puchunga**.
5. Chhote objects: gallery ke liye high-res + tiled/sliced inference (SAHI-style) + NMS merge; camera ke liye resolution/speed balance, inference background isolate mein, frames ke beech smoothing.
6. Confidence/NMS thresholds test data par tune (guess nahi).
7. Box + label + confidence, "kuch nahi mila" message. MobileNet/PoseNet ko ya to alag "classify"/"pose" mode bana kar rakhna ya aap se puch kar hatana (feature hatane se pehle puchunga).
8. Agar aapko COCO se bahar ki classes chahiye (jaise scam-related) → dataset + training plan (Roboflow/Open Images, fine-tune, TFLite export).

### Phase 4 — Login & features
Firebase Auth service layer (alag signup/login controllers), validation, saaf error messages, forgot password (email reset), persistent session (`authStateChanges`), proper logout (Firebase + Google, back stack clear), Google Sign-In ko naye API par, camera/photos permission flows, har button/screen ka test, `GallaryDetailspage` ka asli maqsad aap se confirm.

### Phase 5 — Design
Pehle design direction (palette, typography, light/dark, component samples) aap ko dikhaunga; approval ke baad sab screens: ek theme, `ThemeData` light/dark, loading/empty/error/permission-denied states.

### Phase 6 — Final check
Unit/widget tests (auth validation, detection post-processing, NMS, coordinate mapping), integration jahan mumkin; before/after table `test_images/` par; release build (signing config guide), README with setup steps.

---

## 5. Sawal jin ka jawab chahiye (Phase 2 shuru karne se pehle)
1. Plan approve hai? Kya main Phase 2 shuru karoon?
2. Aapke paas Android phone/emulator hai test ke liye? (iOS ka Mac nahi to iOS sirf code level par.)
3. Firebase project `sciamlogin` aap ka apna hai aur console access hai? (forgot-password email template, Google Sign-In ke liye release SHA-1, API key restriction ke liye.)
4. `test_images/` kab tak de sakte hain? Phase 2 uske baghair ho jayegi.
5. App sirf Android ke liye chahiye ya iOS bhi?
6. `GallaryDetailspage` filename ke hisaab se landmark/jaanwar ka description + YouTube link dikhata hai (banyan_tree.png, eiffel.png, markhor.png...), model se nahi. Kya yeh "info + video link" feature rakhna hai? Mera suggestion: gallery mein asli detection chale, aur description/YouTube link detected class ke hisaab se (jaise "dog" → link) ya hata diya jaye. Aap faisla karein, main khud kuch nahi hataunga.
7. Kya "scam" se matlab koi khaas objects hain (jo COCO mein nahi)? To bata dein.

---

## Progress log
- [x] Phase 1 — Audit (is file ke saath)
- [ ] Phase 2 — Make it run
- [ ] Phase 3 — Detection
- [ ] Phase 4 — Login & features
- [ ] Phase 5 — Design
- [ ] Phase 6 — Final check
