<p align="center">
  <img src="android/app/src/main/res/mipmap-xxxhdpi/ic_launcher.png" width="64" height="64" alt="">
</p>

<h1 align="center">Migalka</h1>

<p align="center">
  <strong>Один пульт для Bluetooth-гирлянд и светодиодных лент</strong><br>
  Локальное управление несколькими устройствами на Android и iOS.
</p>

<p align="center">
  <a href="https://github.com/dvgme/migalka/releases/latest"><strong>Скачать APK</strong></a>
  · <a href="#совместимость">Совместимость</a>
  · <a href="#как-собрать">Как собрать</a>
</p>

![Светодиодная лента и гирлянда на тёмном фоне, от голубого до янтарного](docs/readme/migalka-cover.webp)

## Как появился проект

Сначала я купил в «Чижике» гирлянду на 10 метров. У неё было хорошее приложение Lotus, и всё работало как надо. Потом заказал на Ozon гирлянду на 20 метров. В ней оказался другой контроллер, а вместе с ним ставится ужасное приложение LED_LAMP.

Хотелось включать обе гирлянды, менять цвет и запускать эффекты из одного места. Так за пару вечеров ИИ написал Migalka. Я задавал, что должно работать, и доводил управление под свои гирлянды.

## Что умеет Migalka

- Подключать несколько устройств одновременно и управлять ими как одной группой.
- Включать и выключать свет, менять цвет и яркость у всей группы, запускать программные эффекты и сохранять любимые сцены.
- Сохранять настройки каждой ленты отдельно, включая автоподключение, диапазон яркости и баланс цветов.
- Запускать встроенные эффекты и режимы микрофона на совместимых моделях. Для LEDDMX-03 также доступно расписание.

Чтобы начать, откройте **Устройства → Найти устройства**, подключите гирлянды и отметьте нужные в разделе **Управлять вместе**. Если устройство занято родным приложением, отключите его там. Если гирлянда не появляется в поиске, попробуйте снять фильтр по имени.

![Иллюстрации для восьми сцен Migalka: тропический лес, волна, закат, неоновый тоннель, ледяные горы, свечи, ночной город и лунное озеро](docs/readme/migalka-scenes.webp)

*Иллюстрации световых сцен из приложения.*

## Совместимость

| Семейство | Bluetooth-имя | Управление |
| --- | --- | --- |
| LED LAMP | `LEDDMX-03` | RGB, яркость, встроенные режимы, микрофон, расписание и длина ленты |
| LED LAMP | `LEDBLE-00`–`03`, `LEDCAR-00`, `LEDDMX-00`, `01`, `02`, `04`, `05`, `06` | RGB, яркость и программные эффекты |
| Lotus Lamp X | `ELK-BLEDO`, `ELK-BLEDOM`, `ELK-BLEDOMA`, `ELK-BLEDOMB`, `ELK-BLEDOB`, варианты с `ELK~`, `LED LIGHT STRIP`, `MELK-OA10` | RGB, яркость и программные эффекты |
| duoCo StripX | `MELK-OC21` | RGB, яркость, встроенные режимы, микрофон и длина ленты |

Migalka определяет драйвер по Bluetooth-имени и характеристике записи. В смешанной группе общими остаются питание, цвет, яркость и программные эффекты. Команды для дополнительных моделей сверены с протоколами, а фактическое поведение зависит от прошивки контроллера. Bluetooth Classic, DMX512 и отдельные каналы белого и цветовой температуры пока не поддерживаются.

Форматы команд и примеры обмена описаны в документации протоколов. [LED LAMP](https://github.com/LycheeAPPF/led-ble-car/blob/main/PROTOCOL.md) · [MELK-OA10](https://github.com/wporter82/lotus-lamp-python/blob/main/docs/PROTOCOL.md) · [MELK-OC21](https://github.com/wxx9248/Corner-Floor-Lamp-Controller/blob/main/library/tests/test_protocol.py)

## Как собрать

Проект собран на **Flutter 3.47.8** и **Dart 3.13.7**. Для Android установите Android SDK 36 и JDK 17. Для iOS нужны macOS и Xcode. Для проверки Bluetooth подключите физический телефон.

```sh
git clone https://github.com/dvgme/migalka.git
cd migalka
flutter doctor -v
flutter pub get
```

Для запуска на подключённом телефоне воспользуйтесь Flutter CLI.

```sh
flutter devices
flutter run
```

### Android

Соберите release APK для ARM64.

```sh
flutter build apk --release --target-platform android-arm64
```

APK появится в `build/app/outputs/flutter-apk/app-release.apk`. Проект использует отладочный ключ для локальной установки. Для публикации в магазине настройте свой идентификатор приложения и подпись. [Инструкция Flutter для Android](https://docs.flutter.dev/deployment/android).

### iOS

Откройте `ios/Runner.xcworkspace` в Xcode, выберите команду в **Signing & Capabilities** для цели **Runner** и при необходимости задайте свой Bundle Identifier. Затем соберите архив.

```sh
flutter build ipa --release
```

Подписанный IPA появится в `build/ios/ipa/`. [Инструкция Flutter для iOS](https://docs.flutter.dev/deployment/ios).

## Лицензия

Исходный код Migalka доступен по [лицензии MIT](LICENSE). Можно использовать, изменять и распространять код. При распространении копий или существенных частей сохраняйте файл лицензии и строку авторства со ссылкой на [исходный репозиторий](https://github.com/dvgme/migalka).

Сторонние зависимости распространяются на своих условиях. Для коммерческого использования `flutter_blue_plus` нужна отдельная лицензия. После её получения передайте сборке `--dart-define=COMMERCIAL=true`. [Условия flutter_blue_plus 2.3.17](https://pub.dev/packages/flutter_blue_plus/versions/2.3.17/license).
