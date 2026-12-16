# PLAN.md — Scam Object Detection (scaim_project)

Status: **Part A (redesign) in progress on branch `redesign`. Part B (full test) after Part A. Section 8.**
Phase 1 audit mein koi code change nahi hua tha; Phase 2 ke changes neeche Section 5 mein hain.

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

> Note: "Scaim" sirf app ka naam hai. Scam / fake note / ID card detection ki zaroorat **nahi** hai (user ne confirm kiya).
> Model sirf aam COCO objects pehchanta hai.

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
8. Gallery items (landmarks, jaanwar, phones, SAU buildings) jo COCO se bahar hain → custom model: dataset + training plan, **neeche Section 6 dekhein**.
9. Gallery: filename matching **hata kar** asli detection; description + YouTube link sirf tab dikhana jab model us item ko sach mein pehchane (user decision, Phase 3 mein).

### Phase 4 — Login & features
Firebase Auth service layer (alag signup/login controllers), validation, saaf error messages, forgot password (email reset), persistent session (`authStateChanges`), proper logout (Firebase + Google, back stack clear), Google Sign-In ko naye API par, camera/photos permission flows, har button/screen ka test, `GallaryDetailspage` ka asli maqsad aap se confirm.

### Phase 5 — Design
Pehle design direction (palette, typography, light/dark, component samples) aap ko dikhaunga; approval ke baad sab screens: ek theme, `ThemeData` light/dark, loading/empty/error/permission-denied states.

### Phase 6 — Final check
Unit/widget tests (auth validation, detection post-processing, NMS, coordinate mapping), integration jahan mumkin; before/after table `test_images/` par; release build (signing config guide), README with setup steps.

---

## 5. Phase 2 — Make it run: RESULT

### Aap ke jawab (decisions)
- Test device: emulator (`emulator-5554`, Android 16). Real phone par camera test baqi hai (neeche steps).
- Gallery: filename matching hatani hai, asli detection; description + YouTube link sirf jab model sach mein pehchane (**Phase 3**).
- Sirf Android; `ios/` folder ko haath nahi lagaya.
- Scam / fake note / ID card detection nahi chahiye (is file se hata diya).
- Firebase `sciamlogin` ka console access: **aap ne bataya nahi** (jawab ka template khali tha). Package id aur `google-services.json` **nahi badle**. Section 7 mein exact steps hain.
- `test_images/` Phase 3 se pehle aap denge.

### Kya kiya
| Kaam | Natija |
|---|---|
| Original state commit | `1b41560` |
| `.gitignore` + `.dart_tool`/IDE/generated files untrack | `f00896d`, `6de1823` |
| Android Gradle migration | Declarative `plugins {}` (settings/build/app `.kts`), AGP 9.0.1, Gradle 9.1, Kotlin 2.3.20, Java 17, `namespace` set. `applicationId com.example.scaim_project` **wahi** |
| Manifest | `INTERNET`, `CAMERA`, `<queries>` (url_launcher) main manifest mein; `package=` attr hataya |
| Dependencies | firebase_core 5.3, firebase_auth 7.2, google_sign_in 7.2, camera 0.12.2, image_picker 1.2.4, file_picker 13.6, path_provider 2.1, url_launcher 6.3, get 4.7, `permission_handler 12.0.1` |
| Share plugins | `flutter_share` + `share_extend` + `screenshot` (abandoned, `jcenter()`, build todte the) -> **`share_plus`** |
| `tflite 1.1.2` | `jcenter()` + purana Gradle, build block karta tha -> **`flutter_litert 4.4.0`** (neeche wajah) |
| Camera frames model load ke baad | `CameraHomePage`: pehle model load, phir permission, phir `Camera` widget bante hi stream shuru. Loading / denied / error screens |
| Runtime camera permission | `permission_handler`; denied par message + "Allow camera"; permanently denied par "Open settings" |
| Duplicate assets | `assets/tflite/` hata diya (49 MB), gallery bhi `assets/camera/` models use karti hai. (Is se gallery YOLO ki galat labels file bhi chali gayi) |
| `main.dart` | `availableCameras()` try/catch mein |

### tflite ka replacement: `flutter_litert` — kyon
- `tflite 1.1.2` aur uska drop-in fork `tflite_v2 1.0.0` (2023) dono mein `jcenter()` + AGP 3.6 hai — naye Gradle par build nahi hota.
- `tflite_flutter` ab **discontinued** hai; pub.dev uska official replacement `flutter_litert` batata hai.
- `flutter_litert`: Apache-2.0, `google-ai-edge` org, Dec 2026 mein update, Android/iOS runtime bundled, `IsolateInterpreter` (Phase 3 mein background inference ke liye), `tflite_flutter` ke saath source-compatible.
- Models wahi rakhe (SSD MobileNet, Tiny YOLOv2, MobileNet, PoseNet). Purane plugin ka pre/post-processing Dart mein `lib/tflite_pages/tflite_engine.dart` mein port kiya: SSD decode (+1 label offset), YOLOv2 anchors/softmax/per-class NMS, MobileNet top-N, YUV420->RGB with 90° rotation, `numResultsPerClass: 1` aur purane thresholds **jaise the waise** (tuning Phase 3 mein).
- **Farq jo aap ko pata hona chahiye:** PoseNet ab **single-person** decode hai (har joint ka best point); purana plugin multi-person decode karta tha. Agar multi-person chahiye to Phase 3 mein bataiye, main port karunga.

### Machine-specific masle (aur fix)
- Project `E:` par, pub cache `C:` par -> Kotlin incremental cache "different roots" error. Fix: `kotlin.incremental=false` (`android/gradle.properties`).
- `permission_handler 13.x` ko compileSdk 37 chahiye jo Gradle resolve nahi kar paya -> 12.0.1 pin (compileSdk 36 par chalta hai). Phase 3/4 mein SDK 37 platform sahi install karke upgrade ho sakta hai.
- Gradle ne `Android SDK Platform 37.0` auto-install kar diya tha (`platforms/android-37.0`); chhoda hua hai, nuqsan nahi.

### Verification (maine chalaya)
| Check | Natija |
|---|---|
| `flutter analyze` | **0 errors** (200 info/lint, zyadatar deprecated `withOpacity`, style) |
| `flutter build apk --debug` | **PASS** |
| `flutter build apk --release` | **PASS**, 143.6 MB (debug key se sign — Section 7 dekhein) |
| Debug app emulator par | splash -> Get Started -> Login/SignUp select -> **Login screen load** |
| Release app emulator par | launch, Get Started screen, koi crash nahi |
| Detection engine, asli photo (COCO val2017 #39769, #139) | SSD: `cat 73%`, bed, couch…; YOLO: `cat 61%`; living-room photo: SSD `tv 68% chair 68%`, YOLO `tvmonitor 93% chair 71%` — **sahi objects, sahi jagah** |
| Camera screen | model select -> "Loading model" -> **runtime permission dialog** -> "Don't allow" -> **denied screen + Allow camera** -> allow -> **camera preview + frame stream chal raha** (`Detection took 460–760 ms` emulator par) |

### Jo test NAHI hua (aur exact steps)
1. **Login / signup / Google Sign-In:** credentials nahi hain, Firebase console access confirm nahi. Phase 4 mein test honge. Abhi test: `flutter run`, Login par apna email/password dalen.
2. **Real camera par live detection:** emulator ka virtual scene blocky pattern hai, usme koi COCO object nahi, isliye boxes nahi aaye. Real phone: USB debugging on -> `flutter run --release` -> Login -> Camera -> SSD MOBILENET -> permission allow -> bottle/phone/kursi par camera karein; box + label aana chahiye. Frame rotation (portrait) aur box alignment bhi wahan dekhein.
3. **Gallery detection screen:** `identificationFromGallary` abhi kisi button se juda nahi (audit L16); engine ka image path (`ssdOnImage`) maine alag se verify kiya hai (upar). Screen-level test Phase 3 mein.
4. **`flutter_litert` ARM64 device par:** emulator x86_64 hai. Release APK mein arm64 libs hain, magar real ARM phone par chalana baqi hai.
5. Speed: emulator par YOLO ~1.4 s/image aur SSD frame ~0.5 s; real phone par alag hoga. Inference abhi UI thread par hai (Phase 3 mein isolate).

### Abhi ke known issues (Phase 2 ke scope se bahar)
Audit ke D1–D5, D9–D16, L1–L16 (gallery box Y-scaling, 1 box per class, thresholds, login validation, forgot password, session, Google error handling, filename-matching gallery, UI, etc.) **abhi bhi maujood hain** — woh Phase 3/4/5 ke kaam hain. Sirf yeh Phase 2 mein sath hi theek ho gaye: D3 (pick cancel crash), D13 (model load race), D15 (late controller / `availableCameras` crash), L7 ka `catch` galat type, L11/L12 (manifest permissions), L14 ke naye share API.

---

## 6. Phase 3 addendum — Gallery items aur custom model

Aaj `GallaryDetailspage` mein **29 items** hain (filename se match hote hain). Neeche har item ka COCO coverage hai.
"Generic" ka matlab: COCO sirf aam class jaanta hai (bird, cell phone), khaas cheez nahi (parrot / Oppo A15s / eagle).

| # | Item | Type | COCO 80 mein? | Note |
|---|---|---|---|---|
| 1 | Banyan Tree | tree | **Nahi** | COCO mein tree class nahi |
| 2 | Christ the Redeemer | statue/landmark | **Nahi** | |
| 3 | Great Wall of China | landmark | **Nahi** | |
| 4 | ViVo Y20s | phone model | Generic (`cell phone`) | model pehchanna = custom |
| 5 | Main Gate of SAU Tandojam | building | **Nahi** | sirf is campus ki |
| 6 | Sophia (robot) | robot | **Nahi** (shayad `person` de) | unreliable |
| 7 | Shah Faisal Masjid | landmark | **Nahi** | |
| 8 | Peacock | bird | Generic (`bird`) | species nahi |
| 9 | Ranikot Fort | landmark | **Nahi** | |
| 10 | Mount Everest | landmark | **Nahi** | |
| 11 | Markhor | animal | **Nahi** (`sheep`/`cow` se confuse hoga) | |
| 12 | Minar-e-Pakistan | landmark | **Nahi** | |
| 13 | Parrot | bird | Generic (`bird`) | |
| 14 | Department of ITC (SAU) | building | **Nahi** | sirf is campus ki |
| 15 | Deodar Tree | tree | **Nahi** | |
| 16 | Machu Picchu | landmark | **Nahi** | |
| 17 | Mazar-e-Quaid | landmark | **Nahi** | |
| 18 | Sydney Opera House | landmark | **Nahi** | |
| 19 | Chukar | bird | Generic (`bird`) | |
| 20 | Colosseum | landmark | **Nahi** | |
| 21 | Great Pyramid of Giza | landmark | **Nahi** | |
| 22 | Eiffel Tower | landmark | **Nahi** | |
| 23 | iPhone X | phone model | Generic (`cell phone`) | |
| 24 | Dept. of Crop Production (SAU) | building | **Nahi** | sirf is campus ki |
| 25 | Kremlin | landmark | **Nahi** | |
| 26 | Eagle | bird | Generic (`bird`) | |
| 27 | Infinix Hot 9 Play | phone model | Generic (`cell phone`) | |
| 28 | Oppo A15s | phone model | Generic (`cell phone`) | |
| 29 | Jasmine | flower | **Nahi** (`potted plant` se confuse) | |

**Natija:** 29 mein se **0 items exactly COCO se pehchane ja sakte hain**. 9 ke liye sirf generic class milti hai (bird x5, cell phone x4), baqi 20 ke liye COCO mein kuch nahi. Is liye "asli detection" ke liye custom model chahiye.

### Zaroori faisla: detection ya classification?
Yeh items "object jo image ke andar kahin hai" nahi, balke zyadatar "poori image kis cheez ki hai" hain (Eiffel Tower ki photo). To best approach:
- **Image classifier (29 classes + "none of these")** — fine-tuned MobileNetV3 / EfficientNet-Lite0. Box ki zaroorat nahi, data kam chahiye, TFLite mein chhota (~5–10 MB), mobile par tez.
- Box chahiye to detector (EfficientDet-Lite / YOLO) — par har photo mein box label karna parta hai (10x mehnat).
Meri recommendation: **classifier**, aur COCO detector alag chalta rahe (box wali detection ke liye). Description + YouTube link tab dikhein jab classifier confidence threshold se upar ho (threshold validation data se tune, guess nahi). Confidence kam ho to "pehchana nahi gaya" dikhayen, kuch hardcode nahi.

### Training data: har item ke liye kitni photos
| Cheez | Tadaad |
|---|---|
| Training photos per item | kam az kam **150–300** (alag angle, roshni, doori, background) |
| Validation (alag, training se bilkul different shoot/source) | 30–50 per item |
| Test (final, kabhi training mein nahi) | 30–50 per item |
| "None of these" class (random cheezein, COCO images) | 500+ |
| Total | ~29 x 250 = ~7,000 + ~1,000 negatives |
| SAU campus items (#5, #14, #24) aur 4 phone models (#4, #23, #27, #28) | **sirf aap hi la sakte hain** (apne camera se: har cheez 100+ photos, din/shaam, alag doori) |

### Legal sources
- **Apni khud ki photos** (campus items, phones, Pakistani landmarks): sab se saaf licence. Apne phones se khinchein.
- **Wikimedia Commons** (landmarks, birds, trees): CC BY / CC BY-SA / public domain; har photo ka licence + author record karna hai (attribution file). CC BY-SA models ke liye ambiguous ho sakta hai, is liye CC0 / CC BY / public domain ko prefer.
- **iNaturalist** (birds, markhor, plants, trees): sirf CC0 / CC BY photos filter karke (API licence filter deta hai). NC (non-commercial) wali na len agar app commercial ho sakti hai.
- **Open Images V7** (Google): CC BY 2.0 images; landmarks/birds ki kuch classes milti hain.
- **Google Landmarks Dataset v2:** landmarks (Eiffel, Colosseum, Opera House, Giza…), research licence aur har image ka alag licence — shartein padh kar, commercial use se pehle verify.
- **Nahi karna:** Google Images / Pinterest scrape — copyright.
- Har source ka licence `DATASET_LICENSES.csv` (file, source URL, author, licence) mein rakhenge.

### Training plan (high level)
1. Folder-per-class dataset banana, duplicates hatana (perceptual hash), train/val/test split **source-wise** (ek hi shoot ki photos teeno mein nahi).
2. Colab (free GPU) ya local: transfer learning — MobileNetV3-Small/Large ya EfficientNet-Lite0, ImageNet pretrained, pehle head, phir fine-tune; augmentation (flip, crop, brightness, rotation).
3. Metrics: per-class precision/recall/confusion matrix **test set par**; "none" class ke saath false-positive rate; threshold validation se.
4. Export: TFLite (float16 ya int8 quantised), `labels.txt`, `flutter_litert` se load; Phase 3 ke engine mein naya `classifyImage` path.
5. Gallery UI: top-1 + confidence; threshold se neeche "Item pehchana nahi gaya"; upar ho to description + YouTube link (jo ab tak hardcoded filename se aate the, ab class id se).
6. Test: `test_images/` + held-out test split par before/after table.

Mujhe is plan par aap ka **go-ahead** chahiye (aur photos ka source: aap khud kitni la sakte hain). Training Phase 3 ke andar hi hogi, lekin pehle COCO detector ka baseline + gallery pipeline fixes hongi.

---

## 7. Firebase aur release signing (Phase 4 se pehle)

Aap ne Firebase console access bataya nahi. Package id aur config abhi **nahi** badla. Dono raaste:

**A) Agar `sciamlogin` aap ka hai:** console.firebase.google.com -> `sciamlogin` -> Project settings -> Your apps (Android) -> SHA certificate fingerprints. Debug SHA-1 add karein (`keytool -list -v -keystore %USERPROFILE%\.android\debug.keystore -alias androiddebugkey -storepass android -keypass android`). Authentication -> Sign-in method: Email/Password aur Google enable. Authentication -> Templates -> Password reset (forgot password ke liye).

**B) Agar access nahi, naya project:**
1. console.firebase.google.com -> Add project -> naam (e.g. `scaim-app`) -> Analytics optional.
2. Project overview -> Android icon -> package name `com.example.scaim_project` (ya naya jo aap final karein, jaise `com.<aapka>.scaim`) -> nickname -> Register. **Debug SHA-1** yahin dein (command upar).
3. `google-services.json` download karke `android/app/google-services.json` replace karein (purani file `sciamlogin` ki hai).
4. Build -> Authentication -> Get started -> Sign-in method -> **Email/Password** enable, **Google** enable (support email dein).
5. Release ke liye: release keystore ka SHA-1 + SHA-256 bhi add karein, phir `google-services.json` dobara download.
6. Google Cloud Console -> APIs & Services -> Credentials -> Android API key par restriction: package name + SHA-1.
7. Package id `com.example.*` Play Store par nahi chalta; final id Phase 4 se pehle tay kar lein (badalne par `google-services.json` dobara banana padega).

**Release signing:** abhi release APK debug key se sign hai (Phase 6 mein proper keystore + `key.properties`, jo git mein nahi jayegi). Keystore banane ka command Phase 6 mein dunga.

---

## Progress log
- [x] Phase 1 — Audit
- [x] Phase 2 — Make it run (analyze 0 errors; debug + release APK build; emulator par app, login screen, camera preview + permission flow verified; login/real-phone camera **untested**, steps upar)
- [ ] Phase 3 — Detection (gallery items ka COCO coverage + custom classifier plan Section 6 mein, approval baqi)
- [ ] Phase 4 — Login & features
- [ ] Phase 5 — Design
- [ ] Phase 6 — Final check

---

## 8. NEW ORDER (user instruction after Phase 2): PART A -> PART B

Branch: `redesign`. **Part B tab shuru hogi jab Part A complete + committed ho.**
Phase 3 (detection tuning/custom model) **abhi nahi** — Part B ke baad.

### Part A — Full redesign (checklist, har screen ke baad commit)
- [x] A0 Before screenshots (`docs/screenshots/before/`, 7 screens reachable bina login)
- [x] A1 Design system `lib/theme/` + reusable widgets `lib/core/widgets/` (Manrope bundled, M3 light/dark, tokens)
- [x] A2 App icon + native splash (original artwork)
- [x] A3 Architecture: auth repository (Firebase + in-memory fake for dev/tests), settings/theme controllers, GetX removed
- [x] A4 Onboarding (3 pages, once)
- [x] A5 Login / Signup / Forgot password
- [x] A6 Home (scan + gallery)
- [x] A7 Camera (full-screen, flash, switch, boxes, draggable sheet)
- [x] A8 Gallery result (real engine, box-position fix, nothing-found)
- [x] A9 Settings (+ Advanced, Privacy, About, delete account)
- [x] A10 Screenshots light+dark, review, fix; after screenshots in `docs/screenshots/after/`
- [x] A11 `flutter analyze` 0 errors + release APK builds

Gallery data: `lib/data/gallery_items.dart` (29 items, **no filename matching**). Note: 4 items share one YouTube URL (`pmT0a1FCh1k`), likely placeholder — user review needed.

### Part B — Full test (after Part A)
1 Design on small/large phone, light/dark, big font · 2 Email auth on **Firebase Local Emulator Suite** (debug only, release never points to emulator; live Firebase = NOT TESTED) · 3 Google Sign-In config check + user steps · 4 Gallery (portrait/landscape/rotated/large/no-object/cancel) · 5 Camera (permission, flash, switch, background/resume, open/close x10, 5 min) · 6 Navigation · 7 Release APK flows · 8 Detection report only (no tuning). Output: `TEST_REPORT.md`.

### Play Store (NOT to do yet — research/plan only)
Final package id, release keystore + signing, AAB, app size reduction (models 116 MB -> split ABI/AAB, asset packs), privacy policy URL, account deletion (in-app + web link), Data safety form, listing assets (icon 512, feature graphic 1024x500, screenshots), target API requirement. Verify against Google's *current* official pages. Verify `flutter_litert` publisher + license with links. (Details filled in after Part B.)

### Firebase status
Console access to `sciamlogin` **not confirmed** -> anything needing it is **BLOCKED** (live login test, Google Sign-In real login, release SHA registration). Package id/config unchanged.

### Part A — progress notes (branch `redesign`)
- Screenshots: `docs/screenshots/before/` (old 2022 UI, emulator), `docs/screenshots/after/device/` (new UI on emulator: home, settings, camera live, gallery result light+dark), `docs/screenshots/after/ui/` (23 screens x light+dark, rendered by `flutter test --update-goldens test/screenshots`, real Manrope font; **these are widget-test renders, not device captures**; the synthetic demo photo in the gallery-result golden does not render, the device capture shows the real photo).
- Bugs found by looking at screenshots and fixed during Part A: (1) camera preview/overlay black — `OverflowBox` produced non-normalized constraints; (2) Settings `ListTile` ink hidden by `DecoratedBox` (assertion); (3) Android 12 splash logo cropped by circle mask (padded variant); (4) loading buttons looked disabled; (5) gallery result image had empty bands above/below.
- Auth is behind `AuthRepository`: `FirebaseAuthRepository` (real) and `FakeAuthRepository` (in-memory, used by `lib/main_dev.dart` and tests). `AUTH_EMULATOR` define only works in debug (`kDebugMode`).
- Removed: GetX, old screens, old assets (blue gradient illustrations), `file_picker`. Kept: share (Settings > Share Scaim, Result > share image), logout, theme, model choice (now Advanced), all 29 gallery descriptions/links in `lib/data/gallery_items.dart`.
- PoseNet remains single-person; MobileNet/PoseNet only in Settings > Advanced (camera). Gallery always uses a box model.

---

## 9. PLAY STORE — plan only (NOT done; checked against Google's pages on 2026-12-17)

| Topic | What is required / what to do | Source |
|---|---|---|
| Target API | New apps and updates must target **Android 16 (API 36)** from 31 Aug 2026 (extension to 1 Nov 2026 possible). API 37 is announced for Aug 2027. Our Gradle uses `flutter.targetSdkVersion` of Flutter 3.44 — **verify it is >= 36 before release** (`aapt dump badging`). | [Target API level requirements](https://support.google.com/googleplay/android-developer/answer/11926878) · [policy](https://support.google.com/googleplay/android-developer/answer/16561298) |
| 16 KB page size | Apps targeting Android 15+ must support 16 KB memory pages; releases without it blocked from 1 Feb 2027. **Check `flutter_litert` / camera / Firebase native libs** (`.so` alignment) before release. | [Support 16 KB page sizes](https://developer.android.com/guide/practices/page-sizes) |
| Package id | `com.example.scaim_project` is a placeholder (`com.example.*` is not accepted for a real listing). Pick the final id **before** the first upload: it cannot change later. Changing it needs a new Firebase Android app + new `google-services.json` (**BLOCKED until Firebase console access**). | — |
| Release signing | Create an upload keystore (`keytool -genkey -v -keystore upload.jks -alias upload -keyalg RSA -keysize 2048 -validity 10000`), `android/key.properties` (git-ignored), `signingConfigs.release`. Enrol in Play App Signing. Add the upload **and** Play-signing SHA-1/SHA-256 to Firebase (Google Sign-In). Today release is signed with the debug key. | — |
| AAB | Play requires an Android App Bundle: `flutter build appbundle --release`. | — |
| App size | Today: debug 265 MB, release APK ~149 MB (3 ABIs, 116 MB of models in assets). Plan: AAB (per-ABI split), drop unused models (MobileNet 17 MB, PoseNet 5 MB, YOLOv2 45 MB if not offered), consider quantised/EfficientDet-Lite model in Phase 3, Play Asset Delivery for large models. | — |
| Privacy policy | Needs a **public URL** (in-app text exists: `lib/features/settings/privacy_page.dart`, draft). Must be reviewed by the publisher; must name the third parties (Firebase/Google). | [User Data policy](https://support.google.com/googleplay/android-developer/answer/10144311) |
| Account deletion | App allows account creation -> in-app deletion (**done**: Settings > Delete account) **and a web link** where a user can request deletion without the app (**missing**: needs a hosted page). Freezing/deactivating does not count. | [Account deletion requirements](https://support.google.com/googleplay/android-developer/answer/13327111) |
| Data safety form | Declare: email address, name, user IDs (Firebase Auth), account-deletion answers; camera/photos are processed on-device and not collected. Data shared with Google (Firebase/Sign-In) must be declared accordingly. Fill in Play Console > App content. | [User Data](https://support.google.com/googleplay/android-developer/answer/10144311) |
| Listing assets | App icon 512x512 PNG, feature graphic 1024x500, >= 2 phone screenshots (use `docs/screenshots/after/device/`), short (80) + full description (4000), category, contact email. Content rating questionnaire, target audience. | Play Console |
| Permissions | `CAMERA` (declared in Data safety, runtime request done), `INTERNET`. No storage permission (system photo picker). | — |
| `flutter_litert` provenance | pub.dev publisher **`google.dev`** (verified publisher), repo [google-ai-edge/flutter_litert](https://github.com/google-ai-edge/flutter_litert), license **Apache-2.0** ([LICENSE](https://github.com/google-ai-edge/flutter_litert/blob/main/LICENSE)), latest 4.4.0 (2026-12-14), not archived. Started as a fork of `tflite_flutter`; older versions list the original author's repo (`hugocornellier/flutter_litert`) as homepage — the project is now under Google's org. Package page: [pub.dev/packages/flutter_litert](https://pub.dev/packages/flutter_litert). Models: SSD MobileNet / YOLOv2 / MobileNet / PoseNet files come from the original 2022 project — **their original sources/licences are not recorded in the repo; trace them before publishing** (open task). |
