// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Russian (`ru`).
class AppLocalizationsRu extends AppLocalizations {
  AppLocalizationsRu([String locale = 'ru']) : super(locale);

  @override
  String get chatContinueReply => 'Продолжить с места обрыва';

  @override
  String get chatContinuePrompt =>
      'Продолжи ответ с места обрыва, без повторения уже полученного текста.';

  @override
  String get chatContinueHelp =>
      'Вставьте это в новый чат первым сообщением, а потом отправляйте страницы как обычно. Здесь его можно поправить.';

  @override
  String get chatResendAttachments => 'Повторно отправить вложения из истории';

  @override
  String get chatResendAttachmentsNotice =>
      'В запрос также войдут вложения из предыдущих сообщений.';

  @override
  String get trErrInterrupted => 'поток закрылся без сигнала завершения ответа';

  @override
  String get chatIncompleteResponse => 'Ответ незавершён';

  @override
  String get translatorStream => 'Потоковый ответ (SSE)';

  @override
  String get translatorStreamHelp =>
      'В тестовом чате текст появляется по частям, если сервер поддерживает потоковый ответ OpenAI Chat Completions.';

  @override
  String get translatorStreamTemplateHelp =>
      'Для полного HTTP-запроса «Чат и перевод» поток настраивается в самом шаблоне.';

  @override
  String get httpEditorFormatsHelp =>
      'Для SSE в правилах чата задайте format = sse и путь text к фрагменту ответа. Для multipart укажите Content-Type: multipart/form-data и подставьте files в поле файла в теле JSON.';

  @override
  String get httpEditorCheckResponse => 'Проверить вставленный SSE';

  @override
  String get httpEditorSampleSse =>
      'Вставьте события SSE вместе с пустыми строками';

  @override
  String get httpEditorAttachFile => 'Прикрепить файл';

  @override
  String get httpEditorRemoveFile => 'Убрать файл';

  @override
  String get httpEditorFileTooLarge => 'Файл больше 10 МБ.';

  @override
  String get httpEditorFileNeedsTemplate =>
      'Для отправки файла нужен multipart-шаблон с переменной files в поле файла.';

  @override
  String httpEditorFileConfirm(String name) {
    return 'В тест будет отправлен файл $name.';
  }

  @override
  String get translatorTestFileConfirm => 'Отправить вложения?';

  @override
  String translatorTestFileNetwork(String destination) {
    return 'Вложения и переписка будут отправлены на $destination.';
  }

  @override
  String get modelPromptPreset => 'Заготовка промпта';

  @override
  String get modelPromptPresetStandard => 'Встроенный промпт';

  @override
  String get modelPromptPresetAdd => 'Создать заготовку';

  @override
  String get modelPromptPresetEdit => 'Редактировать заготовку';

  @override
  String get modelPromptPresetNameRequired => 'Введите название.';

  @override
  String get modelPromptPresetNameTaken => 'Это название уже занято.';

  @override
  String get modelPromptPresetTextRequired => 'Введите текст инструкций.';

  @override
  String get modelPromptPresetHelp =>
      'При выборе заготовки её текст копируется в редактор. «Сохранить» применяет текст и сохраняет изменения списка.';

  @override
  String get ownServerAiGuide => 'Промпт для настройки с нейросетью';

  @override
  String get ownServerAiGuideCopy => 'Копировать полный промпт';

  @override
  String get chatsWorkspace => 'Чаты';

  @override
  String get chatUntitled => 'Чат без названия';

  @override
  String get chatEmpty => 'Напишите сообщение или прикрепите изображение.';

  @override
  String get chatNew => 'Новый чат';

  @override
  String get chatNewFolder => 'Новая папка';

  @override
  String get chatThreadTitle => 'Название чата';

  @override
  String get chatConnection => 'Подключение';

  @override
  String get chatCreate => 'Создать';

  @override
  String get chatFolderName => 'Название папки';

  @override
  String get chatPasswordHelp =>
      'Чаты и картинки в папке будут зашифрованы. Сохраните пароль. Восстановить его нельзя.';

  @override
  String get chatPassword => 'Пароль';

  @override
  String get chatRepeatPassword => 'Повторите пароль';

  @override
  String get chatPasswordMismatch => 'Пароли не совпадают';

  @override
  String get chatRequired => 'Заполните поле';

  @override
  String get chatUnlock => 'Открыть папку';

  @override
  String get chatLock => 'Заблокировать папку сейчас';

  @override
  String get chatProtect => 'Установить пароль на папку';

  @override
  String get chatUnlockError => 'Не удалось открыть папку. Проверьте пароль.';

  @override
  String get chatStorageError =>
      'Не удалось прочитать или сохранить чаты. Проверьте папку и закройте другой экземпляр приложения, если он использует эту папку.';

  @override
  String get chatStorageSettings => 'Хранилище чатов';

  @override
  String get chatStorageHelp =>
      'Выберите папку для хранения чатов. При смене расположения откроется библиотека в выбранной папке. Прежняя библиотека останется в своей папке.';

  @override
  String get chatChooseLocation => 'Выбрать папку';

  @override
  String get chatRelock => 'Снова запрашивать пароль';

  @override
  String get chatRelockRestart => 'После перезапуска приложения';

  @override
  String get chatRelock30 => 'Через 30 минут после открытия';

  @override
  String get chatRelock60 => 'Через 60 минут после открытия';

  @override
  String get chatRename => 'Переименовать';

  @override
  String get chatPin => 'Закрепить чат';

  @override
  String get chatUnpin => 'Открепить чат';

  @override
  String get chatMove => 'Переместить в папку';

  @override
  String get chatMovePrivacy =>
      'После перемещения чат будет храниться с настройками защиты папки назначения.';

  @override
  String get chatDelete => 'Удалить чат';

  @override
  String get chatDeleteFolder => 'Удалить папку';

  @override
  String chatDeleteFolderWarning(String folder) {
    return 'Удалить «$folder» вместе со всеми чатами? Восстановить их не получится.';
  }

  @override
  String get chatNoFolder => 'Вне папок';

  @override
  String get chatUnlockToMove =>
      'Откройте защищённую папку, прежде чем перемещать в неё чат.';

  @override
  String get chatAll => 'Все чаты';

  @override
  String get chatChoose => 'Выберите или создайте чат';

  @override
  String get chatTitleSearch => 'Поиск по названию чата';

  @override
  String get chatMessageSearch => 'Поиск сообщений в чате';

  @override
  String get chatNoMessagesFound => 'Сообщения не найдены';

  @override
  String get chatConnectionMissing => 'Подключение этого чата недоступно.';

  @override
  String get chatOwnServerOriginal => 'Свой сервер · Исходное подключение';

  @override
  String chatOwnServerNamed(String name) {
    return 'Свой сервер · $name';
  }

  @override
  String get httpEditorOffline => 'Проверить вставленный JSON';

  @override
  String get httpEditorStatus => 'HTTP-статус примера';

  @override
  String get httpEditorStatusError => 'Введите код от 100 до 599.';

  @override
  String get httpEditorSampleJson => 'Вставьте JSON ответа';

  @override
  String get checkSample => 'Проверить пример';

  @override
  String get fillPromptSample => 'Подставить пример';

  @override
  String get requestTemplateImport => 'Импорт JSON';

  @override
  String get requestTemplateExport => 'Экспорт JSON';

  @override
  String get requestTemplateImported => 'Шаблон импортирован и выбран.';

  @override
  String get requestTemplateTransferError =>
      'Не удалось перенести шаблон. Проверьте формат JSON, пути и отсутствие ключей.';

  @override
  String get openRouterTemplateHelp =>
      'Действует для перевода, тестового чата и сетевого OCR через OpenRouter. Выберите «Настройки профиля», чтобы вернуться к штатным запросам.';

  @override
  String get modelPromptEditor => 'Редактор промпта';

  @override
  String get modelPromptInstructions => 'Свои инструкции';

  @override
  String get modelPromptHelp =>
      'Эти инструкции дополняют встроенный промпт. Оставьте поле пустым, чтобы использовать встроенный промпт. Сохраняйте формат ответа, чтобы приложение могло сопоставить текст с рамками.';

  @override
  String get modelPromptExample => 'Пример ответа для двух рамок';

  @override
  String get modelPromptReply =>
      'Вставьте ответ для локальной проверки формата';

  @override
  String get modelPromptValid => 'Обе рамки сопоставлены.';

  @override
  String get modelPromptInvalidJson => 'В ответе некорректный JSON.';

  @override
  String modelPromptMissing(String frames) {
    return 'Нет подходящего ответа для $frames.';
  }

  @override
  String get modelViaChat => 'Внешний чат';

  @override
  String get modelNotSelected => 'модель не выбрана';

  @override
  String modelForOcr(String model) {
    return 'OCR · $model';
  }

  @override
  String modelForTranslation(String model) {
    return 'Перевод · $model';
  }

  @override
  String modelForCombined(String model) {
    return 'OCR · $model (с переводом)';
  }

  @override
  String get translationReview => 'Проверка перевода';

  @override
  String get translationReviewScope => 'Страницы без главы';

  @override
  String get translationReviewEmpty => 'Нет отмеченных пропусков';

  @override
  String get translationReviewNext => 'Следующий';

  @override
  String get translationReviewRetry => 'Перевести пропуски';

  @override
  String get ownServerProfile => 'Подключение к серверу';

  @override
  String get requestTemplate => 'Шаблон запросов';

  @override
  String get httpEditorChat => 'Чат и перевод';

  @override
  String get httpEditorModels => 'Список моделей';

  @override
  String get httpEditorOperations => 'Полные HTTP-запросы';

  @override
  String get httpEditorLegacy => 'Параметры совместимости';

  @override
  String get httpEditorBalance => 'Остаток';

  @override
  String get httpEditorRequest => 'HTTP-запрос';

  @override
  String get httpEditorResponse => 'Правила разбора ответа (JSON)';

  @override
  String get httpEditorSampleLabel => 'Тестовое сообщение';

  @override
  String get httpEditorSampleMessage => 'Ответь одним словом OK.';

  @override
  String get httpEditorHelp =>
      'Путь считается от базового адреса профиля. Между заголовками и телом JSON оставьте пустую строку. Переменные из примера подставляют активный ключ и данные чата.';

  @override
  String get httpEditorTips =>
      'По умолчанию принимаются коды HTTP 2xx. В statuses можно перечислить конкретные коды. При 401 проверьте заголовок авторизации, при 404 — путь запроса. Если HTTP-запрос успешен, а разбор не удался, сравните пути разбора с полученным JSON.';

  @override
  String get httpEditorPreview => 'Предпросмотр';

  @override
  String get httpEditorSend => 'Отправить тест';

  @override
  String httpEditorConfirm(String request) {
    return 'Отправить $request через этот профиль? Тест выполнит реальный запрос, который может потратить токены или изменить данные на сервере.';
  }

  @override
  String get httpEditorExtracted => 'Результат разбора';

  @override
  String get httpEditorResult => 'Результат теста HTTP';

  @override
  String get httpEditorCopy => 'Копировать отчёт';

  @override
  String get httpEditorApply => 'Использовать запрос';

  @override
  String get requestTemplateNone => 'Настройки профиля';

  @override
  String get requestTemplateHelp =>
      'Пустые поля шаблона берутся из профиля. Правки шаблона применяются ко всем подключениям, где он выбран.';

  @override
  String get requestTemplateAdd => 'Создать шаблон запросов';

  @override
  String get requestTemplateEdit => 'Редактировать шаблон запросов';

  @override
  String get requestTemplateDelete => 'Удалить шаблон запросов';

  @override
  String requestTemplateDeleteHelp(String name) {
    return 'Удалить «$name»? Подключения, которые используют этот шаблон, вернутся к своим настройкам запросов.';
  }

  @override
  String get requestTemplateEditorHelp =>
      'Шаблон можно использовать в нескольких профилях. Адрес, модель и ключ API задаются в каждом профиле отдельно. Пустые поля берутся из профиля. Серые примеры служат подсказкой.';

  @override
  String get requestTemplateName => 'Название шаблона';

  @override
  String get requestTemplateNameRequired => 'Введите название шаблона.';

  @override
  String get requestTemplateNameTaken =>
      'Шаблон с таким названием уже существует.';

  @override
  String get requestTemplateChatPath => 'Путь чата';

  @override
  String get requestTemplateModelsPath => 'Путь списка моделей';

  @override
  String get requestTemplateOptions => 'Дополнительные поля чата (JSON)';

  @override
  String get requestTemplateStatusPath => 'Путь запроса сведений о ключе';

  @override
  String get requestTemplateStatusPathHelp =>
      'Необязательный GET-запрос. Программа использует ключ API выбранного профиля.';

  @override
  String get requestTemplateStatusFields =>
      'Поля ответа со сведениями о ключе (JSON)';

  @override
  String get requestTemplatePathError =>
      'Укажите пути относительно адреса API профиля, без имени сервера и параметров после знака вопроса.';

  @override
  String get requestTemplateOptionsError =>
      'Укажите объект JSON без полей model, messages и stream.';

  @override
  String get requestTemplateCredentialsError =>
      'Данные авторизации вводятся в поле «Ключ API» в профиле.';

  @override
  String get requestTemplateStatusError =>
      'Для сведений о ключе заполните путь запроса и JSON с подписями и путями к полям ответа.';

  @override
  String requestTemplateStatusConsent(String host) {
    return 'Сведения о ключе запрашиваются у $host с сохранённым ключом API.';
  }

  @override
  String get ownServerOriginal => 'Исходное подключение';

  @override
  String get ownServerKeyActive => 'Активный ключ API';

  @override
  String get ownServerKeyFirst => 'Первый ключ';

  @override
  String ownServerKeyNumber(int number) {
    return 'Ключ $number';
  }

  @override
  String get ownServerKeyNone => 'Без ключа';

  @override
  String get ownServerKeyAdd => 'Добавить ключ API';

  @override
  String get ownServerKeyEditNote => 'Редактировать заметку к ключу';

  @override
  String get ownServerKeyValue => 'Новый ключ API';

  @override
  String get ownServerKeyNote => 'Заметка к ключу';

  @override
  String get ownServerKeyNoteHelp =>
      'Необязательная подпись, чтобы различать ключи.';

  @override
  String get ownServerKeyRequired => 'Введите ключ API.';

  @override
  String get ownServerKeyNoteSecret =>
      'Ключ вводится в поле «Ключ API». В заметке укажите его назначение.';

  @override
  String get ownServerKeySaveFailed => 'Не удалось сохранить ключ или заметку.';

  @override
  String get ownServerKeyRemoveBody =>
      'Выбранный ключ и его заметка будут удалены из приложения. Другой сохранённый ключ можно выбрать вручную.';

  @override
  String get ownServerKeysSecureHelp =>
      'Ключи хранятся в защищённом хранилище Windows. Для запросов используется выбранный ниже ключ.';

  @override
  String get ownServerLoadModels => 'Загрузить модели';

  @override
  String get ownServerModelsNeedUrl =>
      'Укажите действительный адрес API и относительный путь списка моделей в настройках.';

  @override
  String ownServerModelsHelp(String host) {
    return 'Загрузить список моделей с $host с сохранённым ключом API, если он задан.';
  }

  @override
  String get ownServerSetupGuideTitle => 'Как подключить свой сервер';

  @override
  String get ownServerCopyGuide => 'Копировать инструкцию';

  @override
  String get ownServerGuideCopied => 'Инструкция скопирована';

  @override
  String get ownServerSetupGuide =>
      '1. В «Настройки → Переводчик → Свой сервер» добавьте профиль кнопкой «+» и дайте ему имя.\n2. Укажите базовый адрес из документации поставщика. Программа дописывает к нему /chat/completions и /models. Указывайте /v1, только если он входит в базовый адрес. Например, RelayModels указывает https://api.relaymodels.com/v1. Для локального сервера или сервера в вашей сети используйте HTTP, если он так настроен.\n3. Сохраните ключ в поле «Ключ API». Локальные серверы часто работают без ключа. Нажмите «Загрузить модели», чтобы выбрать идентификатор модели, или введите его вручную. Если сервер умеет выбирать модель по умолчанию, оставьте поле «Модель» пустым.\n4. Отправьте короткое сообщение в тестовом чате. В «Логах» видны запрос, HTTP-статус и ответ. Перед отправкой логов проверьте текст сообщений. Если нужна помощь в настройке, приложите документацию сервиса и обезличенный отчёт. Ключ вводите только в поле «Ключ API».\n5. В разделе «Дополнительно» можно поменять относительные пути и добавить или убрать поля JSON. Программа ожидает ответ чата в choices[].message.content и идентификаторы моделей в data[].id.';

  @override
  String get ownServerOcrConnection => 'Подключение для распознавания';

  @override
  String get ownServerOcrSearch => 'Поиск по имени или адресу';

  @override
  String get ownServerOcrManual => 'Отдельный адрес (прежние настройки)';

  @override
  String get ownServerOcrMissing =>
      'Профиль удалён. Выберите другое подключение.';

  @override
  String get ownServerOcrConnectionHelp =>
      'Профили общие с переводчиком. Подключение для OCR и модель с поддержкой картинок выбираются здесь.';

  @override
  String get ownServerOcrSharedSettings => 'Настройки общего подключения';

  @override
  String get ownServerOcrSharedSettingsHelp =>
      'Правки адреса, активного ключа или шаблона действуют и в переводчике, когда он использует этот профиль.';

  @override
  String get revokeNetworkInfo =>
      'Приложение забудет разрешение на отправку данных этому серверу и спросит снова при следующей отправке. Ключ останется сохранённым.';

  @override
  String get translatorTestDiagnostics => 'Логи';

  @override
  String get translatorTestDiagnosticsHelp =>
      'Последняя попытка в этом чате. Заголовки авторизации и данные картинок скрыты. Проверьте текст сообщений перед тем, как поделиться логами.';

  @override
  String get translatorTestDiagnosticsEmpty =>
      'Отправьте сообщение, чтобы увидеть запрос и ответ сервера.';

  @override
  String get translatorTestRequest => 'Запрос';

  @override
  String get translatorTestResponse => 'Ответ';

  @override
  String get translatorTestCopyDiagnostics => 'Копировать логи';

  @override
  String ownServerModelsDialogHelp(String host) {
    return 'Список приходит с $host. Программа использует сохранённый ключ, если он задан. Некоторые серверы возвращают только идентификаторы моделей, без сведений о возможностях и ценах.';
  }

  @override
  String ownServerModelsConsent(String host) {
    return 'Отправить сохранённый ключ API на $host, чтобы получить список моделей?';
  }

  @override
  String get ownServerAdd => 'Добавить подключение';

  @override
  String get ownServerRename => 'Переименовать подключение';

  @override
  String get ownServerName => 'Название подключения';

  @override
  String get ownServerNameTaken => 'Подключение с таким именем уже существует.';

  @override
  String get ownServerSearch => 'Поиск по имени, адресу или модели';

  @override
  String get ownServerSortAdded => 'По добавлению';

  @override
  String get ownServerSortName => 'По имени';

  @override
  String get ownServerNoMatches => 'Подключения не найдены';

  @override
  String get ownServerRemoveTitle => 'Удалить подключение?';

  @override
  String get ownServerRemoveBody =>
      'Профиль, его настройки и все сохранённые ключи и заметки будут удалены.';

  @override
  String get blockOrderTooltip =>
      'Номер пузыря в порядке чтения — нажмите, чтобы поставить его на другое место';

  @override
  String blockOrderHere(int n) {
    return '$n — этот пузырь';
  }

  @override
  String blockOrderPlace(int n, String text) {
    return 'Сделать $n-м (сейчас там: $text)';
  }

  @override
  String get rememberPages => 'Помнить прошлые страницы главы (пометка: опыт)';

  @override
  String get rememberPagesOff => 'Выкл. (по умолчанию)';

  @override
  String get rememberPagesInfo =>
      'Идея из Koharu: «одна беседа на главу». С каждой страницей переводчику уходят оригинал и перевод нескольких прошлых страниц той же главы (папки или архива), чтобы имена, термины и тон не менялись от страницы к странице. Подходит нейросетям: OpenRouter, свой сервер, офлайн «Среднее» и выше; OPUS-MT («Низкое») это не использует. Платные переводчики берут деньги и за эти строки — запрос длиннее; офлайн-нейросеть работает медленнее. Берутся страницы, переведённые в этом сеансе работы, не больше 1500 знаков.';

  @override
  String get offlineCheck => 'Проверить перевод';

  @override
  String get offlineCheckTitle => 'Проверка офлайн-перевода';

  @override
  String get offlineCheckHelp =>
      'Напишите или вставьте фразу — увидите, как её переведёт офлайн-переводчик. Ничего не уходит в интернет.';

  @override
  String offlineCheckLevel(String level) {
    return 'Уровень из настроек: $level. Для проверки можно выбрать другой ниже — настройки не изменятся.';
  }

  @override
  String offlineAutoNow(String level) {
    return 'Сейчас «Автоматически» выбрано: $level.';
  }

  @override
  String get offlineCheckEnRu => 'Английский → русский';

  @override
  String get offlineCheckRuEn => 'Русский → английский';

  @override
  String get offlineCheckPhrase => 'Фраза';

  @override
  String get offlineCheckTranslate => 'Перевести';

  @override
  String offlineCheckTime(String seconds) {
    return 'Готово за $seconds с (вместе с загрузкой модели).';
  }

  @override
  String offlineCheckNoModel(int megabytes) {
    return 'Модель этого направления не скачана (около $megabytes МБ).';
  }

  @override
  String get offlineCheckDownload => 'Скачать';

  @override
  String get offlineCheckDownloading => 'Скачивание…';

  @override
  String get translatorTestChat => 'Тестовый чат';

  @override
  String get translatorTestHelp =>
      'Отправьте короткое сообщение, чтобы проверить подключение. Поставщик может списать токены за запрос.';

  @override
  String get translatorTestMessage => 'Сообщение';

  @override
  String get translatorTestSend => 'Отправить';

  @override
  String get translatorTestAttachImage =>
      'Прикрепить изображение (вставка — Ctrl+V)';

  @override
  String get translatorTestPastedImage => 'Изображение из буфера';

  @override
  String get translatorTestRemoveImage => 'Убрать вложение';

  @override
  String get translatorTestImageHint =>
      'Оставьте сообщение пустым, чтобы распознать текст.';

  @override
  String get translatorTestOcrPrompt =>
      'Перепиши текст с изображения дословно.';

  @override
  String get translatorTestInvalidImage =>
      'Не удалось прочитать изображение. Подойдут PNG, JPEG и WebP.';

  @override
  String get translatorTestImageTooLarge =>
      'Изображение больше 10 МБ или 24 мегапикселей.';

  @override
  String get translatorTestImageConfirm => 'Отправить изображение?';

  @override
  String translatorTestImageNetwork(String destination) {
    return 'Изображения и переписка будут отправлены на $destination.';
  }

  @override
  String translatorTestNetwork(String host, String where) {
    return 'Чат отправит переписку на $host ($where).';
  }

  @override
  String get appTitle => 'Comic Translate Screen';

  @override
  String get homeTagline => 'Перевод комиксов на вашем компьютере';

  @override
  String get openFiles => 'Открыть файлы…';

  @override
  String get openFolder => 'Открыть папку…';

  @override
  String get addPages => 'Добавить страницы';

  @override
  String get dropHint => 'или перетащите файлы в это окно';

  @override
  String get supportedFormats =>
      'Картинки (PNG, JPG, WEBP, BMP), архивы комиксов (CBZ, ZIP, EPUB, CBR, CB7, CBT), PDF, файлы Photoshop (PSD) и проекты (.ctsproj)';

  @override
  String get privacyLocal =>
      'Всё работает на этом компьютере, ничего никуда не отправляется.';

  @override
  String privacySends(String host) {
    return 'Для перевода текст отправляется на $host';
  }

  @override
  String get importing => 'Открываю файлы…';

  @override
  String importFailed(String name, String error) {
    return 'Не удалось открыть $name: $error';
  }

  @override
  String skippedFiles(String names) {
    return 'Пропущено (не картинки, не архивы и не PDF): $names';
  }

  @override
  String get noPagesFound => 'В выбранных файлах не найдено страниц';

  @override
  String get closeAll => 'Закрыть все страницы';

  @override
  String get cancel => 'Отмена';

  @override
  String get close => 'Закрыть';

  @override
  String get ok => 'OK';

  @override
  String get save => 'Сохранить';

  @override
  String get removePage => 'Убрать страницу';

  @override
  String get translateAll => 'Перевести всё';

  @override
  String get translateAgain => 'Перевести заново';

  @override
  String get stop => 'Остановить';

  @override
  String get stopping => 'Останавливаю…';

  @override
  String get report => 'Отчёт';

  @override
  String get export => 'Экспорт';

  @override
  String get settings => 'Настройки';

  @override
  String get sourceLanguage => 'Язык оригинала';

  @override
  String get targetLanguage => 'Язык перевода';

  @override
  String get languageAuto => 'Авто';

  @override
  String get languageAutoHint =>
      'Язык оригинала определяется по буквам каждого пузыря (латиница, кириллица, японский, корейский, китайский). Английские страницы точнее читаются, если выбрать English.';

  @override
  String get languageRecent => 'Недавние';

  @override
  String get languagePopular => 'Популярные';

  @override
  String get languageAll => 'Все языки…';

  @override
  String get languageSearch => 'Найти язык';

  @override
  String get languageNoMatch => 'Такого языка нет';

  @override
  String get languageNeedsOtherOcr => 'нужен другой OCR';

  @override
  String get languageNeedsOtherOcrHelp =>
      '«Нужен другой OCR»: выбранный OCR не читает эту письменность. Под таким языком видно, какой OCR программы его читает; любую письменность читают модели, которые видят картинки («Нейросеть по ключу», «Вручную через чат»). OCR выбирается в «Настройки → Распознавание».';

  @override
  String languageReadBy(int count, String names) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Читают: $names',
      many: 'Читают: $names',
      few: 'Читают: $names',
      one: 'Читает: $names',
    );
    return '$_temp0';
  }

  @override
  String get viewOriginal => 'Оригинал';

  @override
  String get viewTranslated => 'Перевод';

  @override
  String get viewMask => 'Маска';

  @override
  String get viewMaskHelp =>
      'Что будет очищено: красным поверх картинки, без перевода. Ярко-красное сотрёт нейросеть, светлое — только заливка ровного фона. Открывается само при кисти, ластике и «Прижать»';

  @override
  String get maskOnly =>
      'Только маска: белым на чёрном, без картинки (видно мелкие дырки и забытые куски)';

  @override
  String get showBoxes => 'Рамки текста';

  @override
  String get zoomFit => 'По размеру окна';

  @override
  String get zoomActual => 'Исходный размер';

  @override
  String get zoomIn => 'Увеличить';

  @override
  String get zoomOut => 'Уменьшить';

  @override
  String get notTranslatedYet => 'Эта страница ещё не переведена';

  @override
  String pageEnlarged(String factor) {
    return 'Увеличена ×$factor для чёткого текста';
  }

  @override
  String get textPanel => 'Текст';

  @override
  String get noTextFound => 'На странице не найден текст';

  @override
  String get translateToSeeText =>
      'Переведите страницу, чтобы увидеть здесь её текст';

  @override
  String get stageLoading => 'Загрузка моделей';

  @override
  String stageDownloading(String percent) {
    return 'Скачивание моделей: $percent%';
  }

  @override
  String get stageDetect => 'Поиск текста';

  @override
  String get stageOcr => 'Распознавание текста';

  @override
  String get stageTranslate => 'Перевод';

  @override
  String get stageClean => 'Удаление текста';

  @override
  String get stageRender => 'Наложение перевода';

  @override
  String get stageExport => 'Сохранение';

  @override
  String progressPage(String current, String total) {
    return 'Страница $current из $total';
  }

  @override
  String remaining(String time) {
    return 'осталось около $time';
  }

  @override
  String pagesSummary(String total, String done) {
    return 'Страниц: $total, переведено: $done';
  }

  @override
  String statusSkipped(String reason) {
    return 'Пропущена: $reason';
  }

  @override
  String get statusDone => 'Переведена';

  @override
  String get statusRunning => 'Обрабатывается';

  @override
  String get reportTitle => 'Отчёт о переводе';

  @override
  String reportSummary(String done, String total, String time) {
    return 'Переведено $done из $total страниц за $time';
  }

  @override
  String get reportCancelled => 'Остановлено до конца';

  @override
  String get reportsPrivacyNote =>
      'Что попадает в отчёт об ошибке: журнал (какие шаги запускались, сколько длились, имена файлов страниц, ошибки) и настройки. Ключи API в нём замазаны, картинок страниц нет. Распознанный и переведённый текст попадает, только пока включён «Режим тестирования», и ещё до 300 знаков ответа онлайн-переводчика, если он прислал испорченный ответ. Отчёты остаются на этом компьютере и сами никуда не отправляются.';

  @override
  String reportTotalPerPage(String time) {
    return 'всего $time';
  }

  @override
  String secondsShort(String value) {
    return '$value с';
  }

  @override
  String minutesSeconds(String minutes, String seconds) {
    return '$minutes мин $seconds с';
  }

  @override
  String stepDoneDetect(String count) {
    return 'Найдено пузырей: $count';
  }

  @override
  String stepDoneRecognize(String count) {
    return 'Распознано пузырей: $count';
  }

  @override
  String stepDoneTranslate(String count) {
    return 'Переведено пузырей: $count';
  }

  @override
  String get stepDoneMask => 'Маска готова';

  @override
  String get stepDoneClean => 'Очистка готова';

  @override
  String stepDoneEmpty(String count) {
    return 'без текста: $count';
  }

  @override
  String stepDoneTime(String what, String time) {
    return '$what — за $time';
  }

  @override
  String stepDonePages(String pages, String time) {
    return '$pages стр., в среднем $time на страницу';
  }

  @override
  String get reportStepTimes => 'Время шагов, в среднем на страницу:';

  @override
  String get reportSkipped => 'Пропущенные страницы';

  @override
  String reportExported(String path) {
    return 'Текст и очищенные страницы сохранены в $path';
  }

  @override
  String get reportNoSkipped => 'Все страницы обработаны.';

  @override
  String reportStopped(String reason) {
    return 'Перевод остановлен: $reason. Остальные страницы не отправлялись.';
  }

  @override
  String get handEditedTitle => 'Есть страницы, исправленные вручную';

  @override
  String handEditedBody(String count) {
    return 'Страниц, исправленных вручную (текст, рамки, оформление или очистка): $count. Если перевести их заново, правки заменятся; вернуть их можно Ctrl+Z на странице, пока программа открыта.';
  }

  @override
  String get handEditedTranslate => 'Перевести заново';

  @override
  String get handEditedSkip => 'Пропустить их';

  @override
  String emptyFramesTitle(int count) {
    return 'Рамок без текста: $count';
  }

  @override
  String get emptyFramesBody =>
      'В этих рамках ещё нет распознанного текста. Возможно, их оставили пустыми специально (звук, рисунок). Распознать их перед переводом или перевести без них? Пустые рамки переводчику не отправляются.';

  @override
  String get emptyFramesRemember =>
      'Запомнить выбор (изменить можно в настройках, раздел «Переводчик»)';

  @override
  String get emptyFramesRead => 'Распознать их';

  @override
  String get emptyFramesSkip => 'Перевести без них';

  @override
  String get emptyFrames => 'Рамки без текста перед переводом';

  @override
  String get emptyFramesHelp =>
      'Что делает «Перевести», если на странице есть рамки без текста.';

  @override
  String get emptyFramesAsk => 'Спрашивать каждый раз';

  @override
  String get emptyFramesAlwaysRead => 'Распознавать их';

  @override
  String get emptyFramesAlwaysSkip => 'Переводить без них';

  @override
  String get missingAddressTitle => 'Нужен адрес сервера';

  @override
  String missingAddressBody(String name) {
    return 'У переводчика «$name» не указан адрес сервера. Укажите его в «Настройки → Переводчик» (например, https://openrouter.ai/api/v1, а для LM Studio — http://localhost:1234/v1) или выберите другой переводчик.';
  }

  @override
  String get missingKeyTitle => 'Нужен ключ API';

  @override
  String missingKeyBody(String name, String host) {
    return '«$name» отправляет текст на $host, а там нужен ключ API. Укажите его в «Настройки → Переводчик» (он хранится в защищённом хранилище Windows) или выберите локальный переводчик.';
  }

  @override
  String get openSettings => 'Открыть настройки';

  @override
  String missingKeyBodyReading(String name, String host) {
    return '«$name» отправляет картинки пузырей на $host, где нужен ключ API. Проверьте выбранное подключение в «Настройки → Распознавание» или сохраните ключ в «Настройки → Переводчик». Также можно выбрать локальное распознавание.';
  }

  @override
  String get showInFolder => 'Показать в папке';

  @override
  String get goToPage => 'Перейти к странице';

  @override
  String reasonModelMissing(String name) {
    return 'модель «$name» не скачана';
  }

  @override
  String get reasonImage => 'не удалось прочитать картинку';

  @override
  String get reasonWorkerStopped =>
      'обработка страниц неожиданно остановилась (подробности в журнале; в настройках можно собрать отчёт об ошибке)';

  @override
  String withDetails(String text, String details) {
    return '$text (подробности: $details)';
  }

  @override
  String get trErrConfig =>
      'подключение не настроено: проверьте адрес, модель и параметры запроса';

  @override
  String get trErrAuth =>
      'сервер не принял ключ API; проверьте ключ в настройках';

  @override
  String get trErrCredits =>
      'на счёте переводчика закончились деньги или кредиты';

  @override
  String get trErrNotFound => 'неверный адрес сервера или название модели';

  @override
  String get trErrRateLimit =>
      'сервер перегружен запросами и просит подождать; попробуйте позже';

  @override
  String get trErrServer => 'сбой на сервере переводчика; попробуйте позже';

  @override
  String get trErrNetwork =>
      'нет связи с сервером переводчика; проверьте интернет';

  @override
  String get trErrTimeout => 'сервер переводчика не ответил вовремя';

  @override
  String get trErrBadReply =>
      'переводчик ответил в виде, который программа не может прочитать';

  @override
  String get trErrCutOff =>
      'ответ оборвался: модели не хватило «Наибольшей длины ответа» (настройки переводчика → «Дополнительно»). Увеличьте её или уменьшите «Страниц в одном запросе»; «думающие» модели тратят длину ещё и на размышления';

  @override
  String get trErrOther => 'ошибка перевода';

  @override
  String get needsArchiveTool =>
      'для CBR, RAR, CB7 и 7Z нужен установленный 7-Zip (7-zip.org) или WinRAR';

  @override
  String get archivePassword =>
      'архив защищён паролем: распакуйте его в 7-Zip или WinRAR и откройте папку';

  @override
  String exportFailed(String error) {
    return 'Не удалось сохранить страницы: $error';
  }

  @override
  String importedAs(String model) {
    return 'установлен как $model';
  }

  @override
  String get notAModelFile => 'не файл известной модели';

  @override
  String get unexpectedError =>
      'Что-то пошло не так. Подробности в журнале; отчёт об ошибке поможет это исправить.';

  @override
  String runFailed(String error) {
    return 'Не удалось начать: $error';
  }

  @override
  String get networkTitle => 'Отправлять текст через сеть?';

  @override
  String networkBody(String name, String host, String where) {
    return '«$name» отправляет распознанный текст на $host ($where).';
  }

  @override
  String get networkWhereLan => 'компьютер в вашей локальной сети';

  @override
  String get networkWhereCloud => 'сервис в интернете';

  @override
  String get networkBodyImage =>
      'Картинки страниц тоже отправляются (настройка «Отправлять картинку страницы»).';

  @override
  String networkBodyReading(String name, String host, String where) {
    return '«$name» отправляет картинки пузырей на $host ($where), чтобы прочитать их текст.';
  }

  @override
  String get networkOffline =>
      'Чтобы работать полностью без сети, выберите локальный переводчик в настройках.';

  @override
  String get allowOnce => 'Разрешить сейчас';

  @override
  String get allowAlways => 'Всегда разрешать для этого сервера';

  @override
  String get downloadTitle => 'Скачать модели?';

  @override
  String downloadBody(String size) {
    return 'Нужны модели, которые ещё не скачаны (всего $size). Они сохранятся на компьютере и дальше будут работать без интернета.';
  }

  @override
  String downloadFrom(String size, String host) {
    return '$size, с $host';
  }

  @override
  String get download => 'Скачать';

  @override
  String downloadFailed(String error) {
    return 'Не удалось скачать: $error';
  }

  @override
  String get exportTitle => 'Выберите папку для переведённых страниц';

  @override
  String exportDone(String count, String path) {
    return 'Сохранено страниц: $count, папка $path';
  }

  @override
  String get nothingToExport => 'Пока нет переведённых страниц';

  @override
  String get settingsGeneral => 'Общие';

  @override
  String get settingsTranslator => 'Переводчик';

  @override
  String get settingsOcr => 'Распознавание';

  @override
  String get settingsCleaning => 'Очистка';

  @override
  String get settingsText => 'Текст';

  @override
  String get settingsUpscale => 'Увеличение';

  @override
  String get settingsExport => 'Экспорт';

  @override
  String get settingsModels => 'Модели';

  @override
  String get settingsAbout => 'О программе';

  @override
  String get theme => 'Тема';

  @override
  String get themeSystem => 'Как в Windows';

  @override
  String get themeLight => 'Светлая';

  @override
  String get themeDark => 'Тёмная';

  @override
  String get uiLanguage => 'Язык интерфейса';

  @override
  String get useGpu => 'Использовать видеокарту (DirectML)';

  @override
  String get useGpuHelp =>
      'На некоторых компьютерах быстрее; если что-то не работает, автоматически используется процессор.';

  @override
  String get testMode => 'Режим тестирования';

  @override
  String get testModeHelp =>
      'Сохраняет все шаги каждого запуска для отчётов об ошибках (занимает место на диске).';

  @override
  String get openLogs => 'Открыть папку логов';

  @override
  String get bugReport => 'Собрать отчёт об ошибке';

  @override
  String get bugReportHelp =>
      'Архив с логами и настройками, без ключей и без картинок.';

  @override
  String bugReportDone(String path) {
    return 'Отчёт сохранён: $path';
  }

  @override
  String unexpectedErrorReported(String path) {
    return 'Что-то пошло не так. Отчёт об ошибке собран: $path';
  }

  @override
  String get autoBugReport => 'Собирать отчёт об ошибке автоматически';

  @override
  String get autoBugReportHelp =>
      'При неожиданной ошибке программа сама сохранит отчёт и покажет, где он лежит. Отчёт остаётся на этом компьютере.';

  @override
  String get autoBugReportOffTitle => 'Выключить автоматические отчёты?';

  @override
  String get autoBugReportOffText =>
      'Это важная функция: отчёт сохраняет, что происходило в самый момент ошибки, — по нему ошибку можно найти и исправить. Он хранится только на вашем компьютере и никуда не отправляется, в нём нет ключей API и картинок страниц.\n\nБез неё отчёт придётся собирать вручную после ошибки, и часть подробностей может уже потеряться.';

  @override
  String get autoBugReportKeepOn => 'Оставить включённым';

  @override
  String get allowAccessibility =>
      'Разрешить экранному диктору и другим программам читать окно';

  @override
  String get allowAccessibilityHelp =>
      'По умолчанию выключено: движок окна (Flutter) может аварийно закрыть программу, если такая программа читает окно в тот момент, когда оно меняется. Включите, если пользуетесь экранным диктором или голосовым доступом. Действует сразу.';

  @override
  String get lastCrashTitle => 'Программа закрылась в прошлый раз';

  @override
  String lastCrashCrashed(String time, String what, String place) {
    return '$time программа закрылась из-за ошибки: $what $place.';
  }

  @override
  String lastCrashUnclean(String time) {
    return 'Сеанс, начатый $time, закончился неожиданно: программу закрыли снаружи (например, «Снять задачу»), компьютер выключился или не хватило памяти. Причина не записана.';
  }

  @override
  String lastCrashMore(String count) {
    return 'Ещё записей: $count — они попадут в отчёт об ошибке.';
  }

  @override
  String get lastCrashAccessibilityHint =>
      'Такая ошибка движка окна бывает, когда другая программа читает окно. Теперь это чтение по умолчанию выключено (Настройки → Общие).';

  @override
  String get lastCrashDetails => 'Подробнее';

  @override
  String get lastCrashReport => 'Создать отчёт об ошибке';

  @override
  String get lastCrashOk => 'Понятно';

  @override
  String get crashWhatAccess => 'обращение к недоступной памяти';

  @override
  String get crashWhatStack => 'переполнение стека';

  @override
  String get crashWhatHeap => 'повреждённая память';

  @override
  String get crashWhatAbort => 'аварийная остановка';

  @override
  String crashWhatOther(String code) {
    return 'ошибка $code';
  }

  @override
  String get crashPlaceWindowEngine => 'в движке окна (Flutter)';

  @override
  String get crashPlaceNeuralEngine => 'в движке нейросетей (ONNX Runtime)';

  @override
  String get crashPlaceLanguageModels =>
      'в движке языковых моделей (llama.cpp)';

  @override
  String get crashPlacePictures => 'в обработке картинок (OpenCV)';

  @override
  String get crashPlaceProgram => 'в самой программе';

  @override
  String get crashPlaceUnknown => 'в неизвестном месте';

  @override
  String crashPlaceOther(String module) {
    return 'в $module';
  }

  @override
  String get autoBugReportTurnOff => 'Выключить';

  @override
  String get translator => 'Переводчик';

  @override
  String get privacyLocalBadge => 'На этом компьютере';

  @override
  String get privacyLanBadge => 'Локальная сеть';

  @override
  String get privacyCloudBadge => 'Интернет';

  @override
  String get sendsDataNoAddress =>
      'Адрес сервера ещё не указан. Текст будет уходить на сервер, адрес которого вы впишете.';

  @override
  String sendsDataWarning(String host) {
    return 'Отправляет текст за пределы компьютера: $host';
  }

  @override
  String get savedSecurely =>
      'Хранится в защищённом хранилище Windows, никогда в файлах и журналах. У каждого переводчика (а позже и у каждого облачного распознавания) свой ключ. Сохранённый ключ целиком не показывается — только последние 4 символа.';

  @override
  String get secretSet => 'Сохранён';

  @override
  String get secretNotSet => 'Не задан';

  @override
  String get secretRemove => 'Удалить ключ';

  @override
  String get approvals => 'Разрешённые серверы';

  @override
  String get approvalsNone => 'Пока нет; программа спросит перед отправкой.';

  @override
  String get revoke => 'Отозвать';

  @override
  String get extraContext => 'Дополнительный контекст для переводчика';

  @override
  String get extraContextHelp => 'Например, имена, мир или стиль комикса.';

  @override
  String get sendPageImage => 'Отправлять картинку страницы';

  @override
  String get sendPageImageHelp =>
      'Помогает некоторым моделям понять сцену; переводчику отправляется вся страница.';

  @override
  String get detector => 'Поиск текста';

  @override
  String get ocr => 'Распознавание текста';

  @override
  String get readLevel => 'Качество распознавания';

  @override
  String get readLevelScreens => 'Качество распознавания для сайтов и игр';

  @override
  String get readLevelSimple => 'Простой — как было раньше';

  @override
  String get readLevelMedium => 'Средний (по умолчанию)';

  @override
  String get readLevelHigh => 'Высокий';

  @override
  String get readLevelUltra => 'Ультра';

  @override
  String get levelAuto => 'Выбирать уровень по памяти автоматически';

  @override
  String levelAutoHelp(String level, String need, String budget) {
    return 'Сейчас: $level, нужно ≈ $need из $budget, которые здесь можно отдать нейросетям.';
  }

  @override
  String levelAutoHelpUnknown(String level, String need) {
    return 'Сейчас: $level, нужно ≈ $need.';
  }

  @override
  String get levelAutoInfo =>
      'Программа сама берёт самый высокий из уровней «Простой», «Средний», «Высокий», который помещается в память этого устройства (выбирается при запуске). На компьютере нейросетям отдаётся вся память, кроме 4 ГБ, но не больше 60 %; на телефоне — 45 % (12 ГБ → 5,4 ГБ). «Ультра» очень медленный — его только вручную. Выбрали уровень сами — автоматический выбор выключается.';

  @override
  String get readLevelInfo =>
      'Уровни действуют для английского, японского, корейского и китайского, включая блоки, определённые в режиме «Авто».\n• Простой использует базовое распознавание.\n• Средний заканчивает работу после быстрой проверки. Для английского результат второй модели сравнивается по словарю. Для японского, корейского и китайского PP-OCR перечитывает сомнительные места и сравнивает прочтения японских блоков, обработанных manga-ocr.\n• Высокий после быстрой проверки отдаёт сомнительные блоки PaddleOCR-VL.\n• Ультра отдаёт PaddleOCR-VL все блоки поддерживаемых языков. Если модель недоступна, остаётся базовое прочтение. PaddleOCR-VL скачивается отдельно (1,8 ГБ).\nДля остальных языков используется базовое распознавание.';

  @override
  String get inpainter => 'Удаление текста';

  @override
  String get cleanLevel => 'Качество очистки';

  @override
  String get cleanLevelSimple => 'Простой — как было раньше';

  @override
  String get cleanLevelMedium => 'Средний';

  @override
  String get cleanLevelHigh => 'Высокий (по умолчанию)';

  @override
  String get cleanLevelCustom => 'Своё сочетание';

  @override
  String get cleanLevelInfo =>
      'Как убирается текст со страницы (время — на слабом ноутбуке без видеокарты, в среднем на страницу):\n• Простой — как было раньше: маска по алгоритму с запасом вокруг букв, перерисовывает нейросеть AOT. Около 4 с.\n• Средний — нейросеть comic-text-detector находит сами буквы, AOT перерисовывает только их: рисунок рядом с текстом почти не задевается, остатков букв в 2–4 раза меньше. Около 6 с.\n• Высокий — то же, но перерисовывает LaMa: лучше всего на сером растре и рисунке. Около 7 с, первый запуск ещё +8 с. Большие страницы — дольше (до 15–20 с).\nБелые пузыри на всех уровнях заливаются сразу, без нейросети. comic-text-detector скачивается отдельно (82 МБ, лицензия GPL-3.0); пока его нет, используется маска «Простого».';

  @override
  String get colourLetters => 'Искать цветные буквы на рисунке по цвету';

  @override
  String get colourLettersInfo =>
      '«Средний» и «Высокий»: comic-text-detector находит цветные буквы на чистом фоне, но на штриховке или растре часто их не видит. Тогда цвет найденных букв ищется во всём блоке текста, и остальные буквы тоже стираются. Работает, только если почти все найденные буквы одного яркого цвета и вокруг текста на рисунке такого цвета нет; чёрный, белый и серый текст не затрагивается. Выключите, если стирается кусок рисунка того же цвета внутри текста.';

  @override
  String get hdStrategy => 'Очистка больших страниц';

  @override
  String get hdResize => 'Уменьшать (быстрее)';

  @override
  String get hdCrop => 'По фрагментам (точнее)';

  @override
  String get hdOriginal => 'Исходный размер (медленно)';

  @override
  String get resizeLimit => 'Уменьшать до (px, длинная сторона)';

  @override
  String get cropMargin => 'Отступ фрагмента (px)';

  @override
  String get cropTrigger => 'Фрагменты начиная с (px)';

  @override
  String get textPrep => 'Подготовка мелкого текста к распознаванию';

  @override
  String get textPrepScreens =>
      'Подготовка мелкого текста к распознаванию (сайты и игры)';

  @override
  String get fixCyrillic => 'Исправлять латинские двойники в кириллице';

  @override
  String get fixCyrillicHelp =>
      '«HET» станет «НЕТ»; может задеть и латинские слова.';

  @override
  String get font => 'Шрифт';

  @override
  String get fontDefault => 'Pangolin (встроенный)';

  @override
  String get minFontSize => 'Наименьший размер (pt)';

  @override
  String get maxFontSize => 'Наибольший размер (pt)';

  @override
  String get textColor => 'Цвет текста';

  @override
  String get outline => 'Обводка';

  @override
  String get outlineColor => 'Цвет обводки';

  @override
  String get outlineWidth => 'Толщина обводки';

  @override
  String get upperCase => 'Заглавные буквы';

  @override
  String get alignment => 'Выравнивание';

  @override
  String get alignLeft => 'Слева';

  @override
  String get alignCenter => 'По центру';

  @override
  String get alignRight => 'Справа';

  @override
  String get placeInBlock => 'Центрировать текст в пузыре';

  @override
  String get lineSpacing => 'Межстрочный интервал';

  @override
  String get bold => 'Жирный';

  @override
  String get italic => 'Курсив';

  @override
  String get underline => 'Подчёркнутый';

  @override
  String get upscaleHelp =>
      'На маленьких страницах перевод рисуется на увеличенной копии, поэтому буквы остаются чёткими. Способ влияет только на рисунок.';

  @override
  String get upscaleMode => 'Когда увеличивать';

  @override
  String get upscaleAuto => 'Автоматически (маленькие страницы)';

  @override
  String get upscaleOff => 'Никогда';

  @override
  String get upscaleWidth => 'До ширины';

  @override
  String get upscaleWidthValue => 'Ширина (px)';

  @override
  String get upscaleMethod => 'Способ';

  @override
  String get upscaleFast => 'Быстро (Lanczos)';

  @override
  String get upscaleGood => 'Хорошо (нейросеть) — позже';

  @override
  String get upscaleBest => 'Лучше (большая нейросеть) — позже';

  @override
  String get imageFormat => 'Формат картинок';

  @override
  String get formatSource => 'Как у исходника';

  @override
  String get autoExport => 'После «Перевести всё» также сохранять';

  @override
  String get autoExportHelp =>
      'В папку comic_translate_<дата> рядом с исходными файлами.';

  @override
  String get exportRawText => 'Распознанный текст';

  @override
  String get exportTranslatedText => 'Переведённый текст';

  @override
  String get exportCleaned => 'Очищенные страницы';

  @override
  String get modelsFolder => 'Папка моделей';

  @override
  String get modelsFolderHelp =>
      'Уже скачанные модели не переносятся сами; скопируйте их или воспользуйтесь импортом.';

  @override
  String get changeFolder => 'Изменить…';

  @override
  String get defaultFolder => 'По умолчанию';

  @override
  String get open => 'Открыть';

  @override
  String get importModels => 'Импорт с диска…';

  @override
  String get importModelsHelp =>
      'Файлы моделей или zip-архивы с другого компьютера; распознаются по контрольной сумме.';

  @override
  String importModelsDone(String count) {
    return 'Установлено файлов моделей: $count';
  }

  @override
  String get modelInstalled => 'Скачана';

  @override
  String get modelMissing => 'Не скачана';

  @override
  String get modelCorrupt => 'Повреждена';

  @override
  String get verify => 'Проверить';

  @override
  String get delete => 'Удалить';

  @override
  String deleteModelConfirm(String name) {
    return 'Удалить «$name»? Её можно будет скачать снова.';
  }

  @override
  String get verifyOk => 'Файлы в порядке';

  @override
  String verifyBad(String files) {
    return 'Повреждённые файлы: $files';
  }

  @override
  String get aboutIndependent =>
      'Независимый проект на основе ogkalu2/comic-translate, не официальная версия.';

  @override
  String get aboutPrivacy =>
      'Без аккаунтов и без телеметрии. Данные уходят с компьютера только к выбранному вами переводчику, и программа сначала спрашивает.';

  @override
  String get license => 'Лицензия: Apache 2.0';

  @override
  String get dataFolder => 'Папка данных';

  @override
  String get thirdPartyLicenses => 'Лицензии компонентов';

  @override
  String aboutAuthor(String author) {
    return 'Автор: $author';
  }

  @override
  String version(String version) {
    return 'Версия $version';
  }

  @override
  String get drawingPages => 'Рисую изменённые страницы…';

  @override
  String get toolPan => 'Рука: двигать страницу, щелчок выбирает пузырь (H)';

  @override
  String get toolBoxes =>
      'Рамки: обвести текст рамкой, двигать и менять размер (R)';

  @override
  String get toolText =>
      'Перевод: двигать, растягивать и поворачивать текст (T)';

  @override
  String get toolBrush =>
      'Кисть: закрасить то, что нужно очистить (B). Shift + щелчок — прямая линия от прошлой точки';

  @override
  String get toolEraser =>
      'Ластик: стереть лишнее из маски (E). Shift + щелчок — прямая линия от прошлой точки';

  @override
  String get brushSize => 'Размер кисти ([ и ])';

  @override
  String get toolFitMask =>
      'Прижать к буквам (G): щелчок по красному куску маски сжимает его вокруг букв. Shift + щелчок — выбрать несколько кусков, потом кнопка «Прижать»';

  @override
  String get fitMargin => 'Запас вокруг букв';

  @override
  String get toolPipette =>
      'Пипетка маски (I): щелчок по букве добавляет её цвет — маска сразу закрашивает этот цвет в рамках текста';

  @override
  String get colourModeHelp =>
      'Маска по цвету букв. Где ищет пипетка: в выбранной рамке, иначе во всех рамках страницы, а если рамок нет — по всей странице (выбор — рядом с цветами). Авто — программа сама ищет цветные буквы на рисунке во время шага «Маска» (то же, что в настройках «Удаление текста»). Пипетка — щёлкайте по буквам, их цвет добавится в маску. Выкл — цвет не ищется';

  @override
  String get colourAuto => 'Авто';

  @override
  String get colourPick => 'Пипетка';

  @override
  String get colourOff => 'Выкл';

  @override
  String get pipetteHint => 'Щёлкните по букве';

  @override
  String pipetteColour(String colour) {
    return '$colour — щелчок убирает этот цвет';
  }

  @override
  String get pipetteTolerance =>
      'Точность цвета: вправо — шире (и бледные края букв), влево — только сам цвет. Рисунок другого цвета не берётся';

  @override
  String pipetteWhereBlock(int n) {
    return 'рамка $n';
  }

  @override
  String pipetteWhereBlocks(String list) {
    return 'рамки $list';
  }

  @override
  String get pipetteWhereAll => 'все рамки';

  @override
  String get pipetteWherePage => 'вся страница';

  @override
  String pipetteWhereLetters(String where) {
    return 'буквы: $where';
  }

  @override
  String pipetteWhereEverything(String where) {
    return 'всё: $where';
  }

  @override
  String get pipetteScopeLetters => 'Буквы в рамках';

  @override
  String get pipetteScopeBoxes => 'Всё в рамках';

  @override
  String get pipetteScopePage => 'Вся страница';

  @override
  String get pipetteScopeHelp =>
      'Где искать цвет. Буквы в рамках — только куски цвета, целиком лежащие в рамке: рисунок того же цвета вокруг пузыря выходит за рамку и не берётся. Всё в рамках — весь цвет в рамке (с небольшим запасом). Вся страница — везде. Если рамок нет — вся страница';

  @override
  String get fitAll => 'Прижать все';

  @override
  String fitPicked(int n) {
    return 'Прижать ($n)';
  }

  @override
  String get fitButtonHelp =>
      'Прижимает выбранные куски маски к буквам. Выбрать кусок или снять выбор — Shift + щелчок по нему. Если ничего не выбрано — все куски маски на странице';

  @override
  String get fitNoPiece => 'Здесь нет маски: щёлкните по красному куску';

  @override
  String fitNoLetters(int n) {
    return 'Букв не нашлось (кусков: $n) — оставлены как были';
  }

  @override
  String fitDone(int n) {
    return 'Прижато кусков: $n';
  }

  @override
  String get clearMask => 'Убрать всю маску';

  @override
  String get undo => 'Отменить (Ctrl+Z)';

  @override
  String get redo => 'Повторить (Ctrl+Y)';

  @override
  String get stepDetect => 'Найти текст';

  @override
  String get stepDetectHelp =>
      'находит текст на странице и обводит его рамками';

  @override
  String get stepRecognize => 'Распознать';

  @override
  String get stepRecognizeHelp => 'читает текст в рамках';

  @override
  String get stepTranslate => 'Перевести';

  @override
  String get stepTranslateHelp =>
      'переводит распознанный текст страницы (если нужно, сначала находит и читает его)';

  @override
  String get stepTranslateMore => 'Распознать, перевести или всё сразу';

  @override
  String get stepReadAndTranslate => 'Распознать и перевести';

  @override
  String get stepReadAndTranslateHelp =>
      'Два шага: заново читает все рамки выбранным распознавателем, затем передаёт текст выбранному переводчику. Одним запросом — когда распознаёт нейросеть по ключу с «Распознавать и переводить одним запросом» в её настройках.';

  @override
  String get stepReadAndTranslateTogether =>
      'Распознать и перевести одним запросом';

  @override
  String get stepReadAndTranslateTogetherHelp =>
      'Нейросеть по ключу заново читает все рамки и переводит их в тех же запросах.';

  @override
  String get stepMask => 'Маска';

  @override
  String get stepMaskHelp =>
      'отмечает красным буквы, которые нужно убрать; поправьте кистью и ластиком';

  @override
  String get stepClean => 'Очистить';

  @override
  String get stepCleanHelp => 'убирает отмеченный текст с картинки';

  @override
  String get fontFile => 'Файл шрифта…';

  @override
  String get fontSize => 'Размер';

  @override
  String get sizeAuto => 'Авто';

  @override
  String get sizeUnknown => 'Размер подберётся, когда в пузыре будет перевод';

  @override
  String get colorAuto => 'Как в оригинале';

  @override
  String get textStyle => 'Начертание';

  @override
  String get verticalText => 'Вертикальный текст';

  @override
  String get rotation => 'Поворот';

  @override
  String get styleToAll => 'Ко всем на странице';

  @override
  String get styleReset => 'Сбросить';

  @override
  String get findReplace => 'Поиск и замена (Ctrl+F)';

  @override
  String get noBlocksHint =>
      'На этой странице ещё нет рамок с текстом. Нажмите «Найти текст» над страницей или «Перевести всё», либо нарисуйте рамки инструментом «Рамки».';

  @override
  String get recognizeBlock => 'Распознать эту рамку заново';

  @override
  String get translateBlock => 'Перевести эту рамку заново';

  @override
  String get deleteBlock => 'Удалить рамку (Delete)';

  @override
  String get deselect => 'Свернуть (Esc)';

  @override
  String get sourceText => 'Распознанный текст';

  @override
  String get ocrCompareReadings => 'Сравнить варианты OCR';

  @override
  String get ocrCurrentReading => 'Текущий текст';

  @override
  String get ocrOtherReading => 'Другой вариант';

  @override
  String get ocrUseOtherReading => 'Использовать другой вариант';

  @override
  String get translationText => 'Перевод';

  @override
  String get textLook => 'Оформление текста';

  @override
  String get findHint => 'Найти';

  @override
  String get matchCase => 'С учётом регистра';

  @override
  String get wholeWord => 'Слово целиком';

  @override
  String get useRegex => 'Регулярное выражение';

  @override
  String get preserveCase =>
      'Сохранять регистр: замена пишется так же, как найденное (привет → мир, ПРИВЕТ → МИР, Привет → Мир)';

  @override
  String get previousMatch => 'Предыдущее (Shift+Enter)';

  @override
  String get nextMatch => 'Следующее (Enter)';

  @override
  String get searchInTranslation => 'В переводе';

  @override
  String get searchInSource => 'В распознанном тексте';

  @override
  String get searchAllPages => 'Все страницы';

  @override
  String get searchThisPage => 'Эта страница';

  @override
  String badRegex(String error) {
    return 'Ошибка в регулярном выражении: $error';
  }

  @override
  String matchesSummary(String count, String pages) {
    return 'Найдено: $count, страниц: $pages';
  }

  @override
  String get replaceHint => 'Заменить на';

  @override
  String get replace => 'Заменить';

  @override
  String get replaceAll => 'Заменить все';

  @override
  String replacedCount(String count) {
    return 'Заменено: $count';
  }

  @override
  String get shortcutsTitle => 'Горячие клавиши';

  @override
  String get shortcutsTooltip => 'Горячие клавиши (F1)';

  @override
  String get keysGroupFiles => 'Страницы';

  @override
  String get keysGroupTools => 'Инструменты';

  @override
  String get keysGroupEdit => 'Правка';

  @override
  String get keysGroupMouse => 'Мышь';

  @override
  String get keyOpen => 'Открыть файлы';

  @override
  String get keyTranslateAll => 'Перевести всё';

  @override
  String get keyPan => 'Рука: двигать страницу, выбрать пузырь';

  @override
  String get keyBoxes => 'Рамки вокруг текста';

  @override
  String get keyText => 'Двигать, растягивать и поворачивать перевод';

  @override
  String get keyBrush => 'Кисть: отметить, что очистить';

  @override
  String get keyEraser => 'Ластик: снять отметку';

  @override
  String get keyFitMask => 'Прижать маску к буквам';

  @override
  String get keyPipette => 'Пипетка маски';

  @override
  String get keyUndo => 'Отменить';

  @override
  String get keyRedo => 'Повторить';

  @override
  String get keyDelete => 'Удалить выбранную рамку';

  @override
  String get keyDeselect => 'Снять выбор с пузыря';

  @override
  String get keyFind => 'Поиск и замена';

  @override
  String get keyFindNext => 'Следующее / предыдущее совпадение (в поле поиска)';

  @override
  String get mouseWheel => 'Колёсико';

  @override
  String get mouseWheelHelp => 'Приблизить и отдалить';

  @override
  String get mouseMiddle => 'Средняя кнопка, тянуть';

  @override
  String get mouseMiddleHelp => 'Двигать страницу в любом инструменте';

  @override
  String get mouseDouble => 'Двойной щелчок по переводу';

  @override
  String get mouseDoubleHelp =>
      'Правка его текста в правой панели (инструмент «Перевод»)';

  @override
  String get keysNote =>
      'Клавиши без Ctrl и Alt не срабатывают, пока вы печатаете в поле. Работают при любой раскладке. Изменить их: Настройки → Клавиши.';

  @override
  String get keysGroupWindow => 'Окно';

  @override
  String get keyHelp => 'Этот список клавиш';

  @override
  String get keyFullScreen => 'Во весь экран и обратно';

  @override
  String get keyPreviousPage => 'Предыдущая страница';

  @override
  String get keyNextPage => 'Следующая страница';

  @override
  String get keyBrushSmaller => 'Кисть меньше';

  @override
  String get keyBrushLarger => 'Кисть больше';

  @override
  String get settingsKeys => 'Клавиши';

  @override
  String get keysSettingsHelp =>
      'Щёлкните по действию, чтобы назначить ему другую клавишу или сочетание. Клавиши без Ctrl и Alt не срабатывают, пока вы печатаете в поле.';

  @override
  String get keysNone => 'нет клавиши';

  @override
  String get keysChange => 'Изменить клавишу';

  @override
  String get keysDefault => 'Вернуть клавишу по умолчанию';

  @override
  String keysCaptureTitle(String action) {
    return 'Новая клавиша: $action';
  }

  @override
  String get keysCaptureBody =>
      'Нажмите клавишу или сочетание с Ctrl, Shift или Alt.';

  @override
  String keysCaptureTaken(String action) {
    return 'Сейчас это сочетание у «$action» — там оно будет снято.';
  }

  @override
  String get keysCaptureReserved =>
      'Эта клавиша нужна полям ввода и окнам; выберите другую.';

  @override
  String get keysCaptureNoKey => 'Без клавиши';

  @override
  String get fullScreenOn => 'Полноэкранный режим. Выйти — F11.';

  @override
  String secretSavedTail(String tail) {
    return 'Сохранён: …$tail';
  }

  @override
  String get secretShow => 'Показать введённое';

  @override
  String get secretHide => 'Скрыть';

  @override
  String get secretReplace => 'Заменить';

  @override
  String get secretReplaceHint =>
      'Вставьте новый ключ, чтобы заменить сохранённый';

  @override
  String get secretRemoveTitle => 'Удалить ключ?';

  @override
  String get secretRemoveBody =>
      'Сохранённый ключ будет удалён из защищённого хранилища Windows. Чтобы снова переводить через этот сервис, вставьте ключ заново. Сам ключ на сайте сервиса продолжит действовать: если он больше не нужен, отзовите его там.';

  @override
  String get keyStatusCheck => 'Сведения о ключе';

  @override
  String get keyStatusRefresh => 'Обновить сведения о ключе';

  @override
  String keyStatusHelp(String host) {
    return 'Спрашивает у $host имя ключа, лимит и сколько осталось. Отправляется только ключ и только по нажатию; ответ виден до закрытия программы.';
  }

  @override
  String get keyStatusNeedsKey => 'Сначала сохраните ключ API';

  @override
  String get keyStatusChecking => 'Проверяю…';

  @override
  String keyStatusLimit(String limit, String used, String left) {
    return 'Лимит $limit, потрачено $used, осталось $left';
  }

  @override
  String keyStatusNoLimit(String used) {
    return 'У ключа нет лимита. Потрачено: $used';
  }

  @override
  String keyStatusToday(String today, String month) {
    return 'Потрачено сегодня (по UTC): $today, за месяц: $month';
  }

  @override
  String get keyStatusDelay =>
      'Сервер обновляет эти цифры с задержкой в несколько минут; расход ниже считается сразу.';

  @override
  String get keyStatusResetDaily => 'Лимит обновляется каждый день.';

  @override
  String get keyStatusResetWeekly => 'Лимит обновляется каждую неделю.';

  @override
  String get keyStatusResetMonthly => 'Лимит обновляется каждый месяц.';

  @override
  String keyStatusFree(String used, String limit, String left) {
    return 'Бесплатные модели сегодня: $used из $limit запросов, осталось $left';
  }

  @override
  String get keyStatusFreeNote =>
      'У бесплатных моделей есть ещё предел — около 20 запросов в минуту; заранее сервер его не сообщает.';

  @override
  String keyStatusLabel(String label) {
    return 'Ключ: $label';
  }

  @override
  String priceHint(String requests, String cost) {
    return 'Прошлые запросы этой модели ($requests): ≈ $cost за 10 пузырей (примерно страница).';
  }

  @override
  String get keyStatusFreeTier =>
      'Бесплатный аккаунт: кредиты ни разу не покупались, поэтому у бесплатных моделей меньше запросов в день.';

  @override
  String get keyStatusPaidTier =>
      'На этот аккаунт покупали кредиты: у бесплатных моделей больше запросов в день.';

  @override
  String get modelsChoose => 'Выбрать…';

  @override
  String modelsChooseHelp(String host) {
    return 'Список моделей с $host; ваш ключ туда не отправляется';
  }

  @override
  String modelsTitle(String host) {
    return 'Модели $host';
  }

  @override
  String modelsHelp(String host) {
    return 'Список приходит с $host; ничего вашего туда не отправляется (ключ тоже). Цены — за миллион токенов (токен — примерно 3–4 буквы): за запрос и за ответ. У бесплатных моделей ограничено число запросов в день (см. «Сведения о ключе» в настройках переводчика).';
  }

  @override
  String get modelsSearch => 'Поиск: название или id';

  @override
  String get modelsNewest => 'Сначала новые';

  @override
  String get modelsCheapest => 'Сначала дешёвые';

  @override
  String get modelsByName => 'По названию';

  @override
  String get modelsByContext => 'Сначала с большим контекстом';

  @override
  String get modelsFreeOnly => 'Только бесплатные';

  @override
  String get modelsVisionOnly => 'Видит картинки';

  @override
  String get modelsVisionHelp =>
      'Нужно, когда переводчику уходит картинка страницы («Отправлять картинку страницы»)';

  @override
  String get modelsVisionUnknown =>
      'Сервер не сообщает, какие модели видят картинки: выберите такую по документации сервиса.';

  @override
  String modelsCount(int shown, int total) {
    return 'Показано: $shown из $total';
  }

  @override
  String get modelsFree => 'бесплатно';

  @override
  String modelsPrice(String prompt, String completion) {
    return 'запрос $prompt · ответ $completion за миллион';
  }

  @override
  String modelsContext(String tokens) {
    return 'контекст $tokens';
  }

  @override
  String get modelsVision => 'видит картинки';

  @override
  String get modelsNone => 'Таких моделей нет';

  @override
  String modelsFailed(String reason) {
    return 'Не удалось получить список: $reason';
  }

  @override
  String get modelsRetry => 'Повторить';

  @override
  String get modelsRefresh => 'Обновить список';

  @override
  String get historyOpen => 'История запросов';

  @override
  String get historyPage => 'Что ответил переводчик';

  @override
  String get historyTitle => 'История переводчика';

  @override
  String historyHelp(String keep) {
    return 'Последние $keep запросов по сети — от страниц комиксов и от экранного переводчика: что ушло модели и что она ответила, как есть. Хранится только на этом устройстве; ключ сюда не попадает. Картинки — только если включено «Сохранять картинки, отправленные моделям».';
  }

  @override
  String historyOnlyPage(String page) {
    return 'Только $page';
  }

  @override
  String historyCount(int shown, int total) {
    return 'Показано: $shown из $total';
  }

  @override
  String get historyNone =>
      'Запросов ещё нет. Они появятся здесь после перевода через OpenRouter или свой сервер.';

  @override
  String get historyNoneForPage =>
      'Для этой страницы запросов нет. Снимите фильтр, чтобы увидеть все.';

  @override
  String historyOk(int count) {
    return 'Переведено пузырей: $count';
  }

  @override
  String historyMissing(int got, int total) {
    return 'Переведено $got из $total: на часть пузырей в ответе ничего нет';
  }

  @override
  String historyFailed(String error) {
    return 'Ошибка: $error';
  }

  @override
  String historySeconds(String seconds) {
    return '$seconds с';
  }

  @override
  String get historyImage => 'с картинкой страницы';

  @override
  String historyTokens(int input, int output) {
    return 'токены: $input в запросе, $output в ответе';
  }

  @override
  String historyWarnings(String warnings) {
    return 'При разборе ответа: $warnings';
  }

  @override
  String get historySent => 'Отправлено';

  @override
  String get historyReply => 'Ответ (как пришёл)';

  @override
  String get historyNoReply => '(ответа нет)';

  @override
  String get historyClear => 'Очистить историю';

  @override
  String get historyClearAsk => 'Очистить всю историю запросов?';

  @override
  String get historyCopied => 'Скопировано';

  @override
  String get historyAgain => 'досылка';

  @override
  String get untranslatedMark => 'нет перевода';

  @override
  String get untranslatedHelp =>
      'В ответе переводчика для этого пузыря ничего не было: на картинке остаётся оригинальный текст. Впишите перевод или нажмите «Перевести» у пузыря.';

  @override
  String get reportUntranslated =>
      'Пузыри без перевода (оригинальный текст остался):';

  @override
  String get reportUnread =>
      'Пузыри, которые модель не прочитала (остались без текста; «Распознать» на пузыре — ещё раз):';

  @override
  String reportUntranslatedCount(int count) {
    return 'пузырей: $count';
  }

  @override
  String keyStatusFailed(String reason) {
    return 'Не удалось проверить: $reason';
  }

  @override
  String keyStatusAt(String time) {
    return 'Проверено в $time';
  }

  @override
  String get usageTitle => 'Расход на этом компьютере';

  @override
  String get usageHelp =>
      'Программа считает запросы по ответам серверов. Счётчик хранится только на этом компьютере и никуда не отправляется. Токены со значком ≈ посчитаны примерно: этот сервер их не сообщает.';

  @override
  String get usageNone => 'Запросов к серверам перевода ещё не было.';

  @override
  String get usageModel => 'Модель';

  @override
  String get usageToday => 'Сегодня';

  @override
  String get usageTotal => 'Всего';

  @override
  String usageRequests(String count) {
    return 'запросов: $count';
  }

  @override
  String usageTokens(String count) {
    return 'токенов: $count';
  }

  @override
  String usageCost(String cost) {
    return 'стоимость: $cost';
  }

  @override
  String usageSince(String date) {
    return 'Считается с $date';
  }

  @override
  String get usageReset => 'Сбросить счётчик';

  @override
  String get usageResetTitle => 'Сбросить счётчик?';

  @override
  String get usageResetBody =>
      'Счётчик на этом компьютере начнётся с нуля. На серверах и в вашем аккаунте ничего не изменится.';

  @override
  String get reset => 'Сбросить';

  @override
  String get openProject => 'Открыть проект…';

  @override
  String get saveProject => 'Сохранить проект (Ctrl+S)';

  @override
  String get saveProjectAs => 'Сохранить проект как… (Ctrl+Shift+S)';

  @override
  String get recentProjects => 'Недавние проекты';

  @override
  String get projectFileType => 'Проекты Comic Translate Screen';

  @override
  String get untitledProject => 'Без названия';

  @override
  String projectSavedAt(String time) {
    return 'Сохранено в $time';
  }

  @override
  String get projectSaving => 'Сохраняю…';

  @override
  String get projectUnsaved => 'Не сохранено';

  @override
  String get projectNoFile => 'Ещё не сохранено в проект (Ctrl+S)';

  @override
  String projectSaveFailed(String error) {
    return 'Не удалось сохранить проект: $error';
  }

  @override
  String projectOpenFailed(String error) {
    return 'Не удалось открыть проект: $error';
  }

  @override
  String get projectNewer =>
      'он сохранён более новой версией программы — обновите программу';

  @override
  String get projectNotProject => 'это не файл проекта Comic Translate Screen';

  @override
  String get projectDamaged => 'файл повреждён';

  @override
  String get unsavedTitle => 'Сохранить изменения?';

  @override
  String get unsavedNew =>
      'Страницы и правки ещё не сохранены в проект. Если их не сохранить, они пропадут.';

  @override
  String unsavedProject(String name) {
    return 'В проекте «$name» есть несохранённые изменения.';
  }

  @override
  String get dontSave => 'Не сохранять';

  @override
  String get saveAs => 'Сохранить как…';

  @override
  String get recoveryTitle => 'Восстановить прошлую работу?';

  @override
  String recoveryBody(String pages, String time) {
    return 'В прошлый раз программа закрылась, не сохранив работу. Сохранилась копия: страниц — $pages, $time.';
  }

  @override
  String get recoveryRestore => 'Восстановить';

  @override
  String get recoveryDiscard => 'Удалить копию';

  @override
  String get recoveryRestored =>
      'Прошлая работа восстановлена. Сохраните её в проект, чтобы не потерять.';

  @override
  String get fileNotFound => 'Файл не найден';

  @override
  String get removeFromList => 'Убрать из списка';

  @override
  String get settingsProjects => 'Проекты';

  @override
  String get projectAutosave => 'Автосохранение проекта';

  @override
  String get projectAutosaveHelp =>
      'Проект, у которого есть файл, сохраняется сам через пару секунд после каждой правки и после каждой страницы «Перевести всё». Работа, ещё не сохранённая в проект, копируется вскоре после открытия страниц и дальше регулярно (ниже), чтобы её можно было восстановить после сбоя.';

  @override
  String get openingProject => 'Открываю проект…';

  @override
  String get keySave => 'Сохранить проект';

  @override
  String get keySaveAs => 'Сохранить проект в новый файл';

  @override
  String get exportWhat => 'Что сохранить';

  @override
  String get exportTranslatedPages => 'Страницы с переводом';

  @override
  String get exportCleanedPages => 'Очищенные страницы (без текста)';

  @override
  String get exportRecognizedJson => 'Распознанный текст (JSON)';

  @override
  String get exportTranslatedJson => 'Перевод текстом (JSON)';

  @override
  String get exportWhere => 'Сохранить как';

  @override
  String get exportFolder => 'Папка';

  @override
  String get exportReaderNote =>
      'CBZ, CB7 и PDF — для читалок комиксов: в них только картинки одного вида (с переводом, если он выбран), без текстов.';

  @override
  String get exportNeeds7zip => 'Для CB7 нужен установленный 7-Zip';

  @override
  String get exportPdfFormat =>
      'В PDF формат PNG сохраняет картинку без потерь, остальные становятся JPEG.';

  @override
  String get exportWhich => 'Страницы';

  @override
  String exportAllPages(String count) {
    return 'Все готовые ($count)';
  }

  @override
  String get exportCurrentPage => 'Только текущая';

  @override
  String exportByChapter(String count) {
    return 'Отдельный файл для каждой главы ($count)';
  }

  @override
  String get exportStart => 'Экспортировать…';

  @override
  String get exportingPages => 'Экспортирую…';

  @override
  String exportSaved(String path) {
    return 'Сохранено: $path';
  }

  @override
  String get fontAdd => 'Добавить шрифт…';

  @override
  String get fontAddHelp =>
      'Шрифты копируются в папку программы и появляются во всех списках шрифтов. Проект хранит шрифты, которые использованы в его пузырях.';

  @override
  String fontsAdded(String count) {
    return 'Добавлено шрифтов: $count';
  }

  @override
  String get fontRemove => 'Убрать шрифт';

  @override
  String get boxesAll => 'Все рамки';

  @override
  String boxesGrow(String px) {
    return 'Все рамки больше на $px px';
  }

  @override
  String boxesShrink(String px) {
    return 'Все рамки меньше на $px px';
  }

  @override
  String get boxesDeleteAll => 'Удалить все рамки страницы';

  @override
  String get languagesForAll => 'Языки этой страницы — для всех страниц';

  @override
  String pagesPicked(String count) {
    return 'Выбрано страниц: $count';
  }

  @override
  String get pagesPickedClear => 'Снять выбор';

  @override
  String stepsForPicked(String count) {
    return 'для выбранных страниц: $count';
  }

  @override
  String get mousePickPages => 'Ctrl / Shift + щелчок по странице';

  @override
  String get keyPickPages => 'Выбрать несколько страниц для шагов';

  @override
  String get mousePickBubbles => 'Ctrl / Shift + щелчок по пузырю';

  @override
  String get keyPickBubbles =>
      'Выбрать несколько пузырей (на странице и в панели «Текст»): оформление, «кто говорит», шаги и удаление — сразу для всех; выбранные рамки перетаскиваются вместе';

  @override
  String get settingsReset => 'Сбросить раздел';

  @override
  String get settingsResetAll => 'Сбросить все настройки';

  @override
  String get settingsResetTitle => 'Сбросить настройки?';

  @override
  String settingsResetBody(String name) {
    return 'Настройки раздела «$name» вернутся к начальным. Ключи API, проекты и скачанные модели не затрагиваются.';
  }

  @override
  String get settingsResetAllBody =>
      'Все настройки вернутся к начальным, в том числе адрес и модель переводчика и разрешённые серверы. Ключи API, список недавних проектов и скачанные модели не затрагиваются. Если модели лежали в другой папке, программа снова будет искать их в обычной (сами файлы останутся на месте).';

  @override
  String get settingsResetDone => 'Настройки сброшены';

  @override
  String get mouseGrab => 'Пробел или Ctrl + левая кнопка, тянуть';

  @override
  String get modelDetector => 'Поиск текста и пузырей (RT-DETR)';

  @override
  String get modelDetectorInfo =>
      'Находит на странице текст и пузыри. Нужна всегда, для любого языка. Небольшая и быстрая.';

  @override
  String get modelAot => 'Очистка текста (AOT)';

  @override
  String get modelAotInfo =>
      'Стирает исходный текст и дорисовывает фон под ним. Стоит по умолчанию: быстрая, подходит для слабых компьютеров.';

  @override
  String get modelLama => 'Очистка текста, качественнее (LaMa)';

  @override
  String get modelLamaInfo =>
      'Аккуратнее восстанавливает рисунок под текстом, особенно на сером растре и под звукоподражаниями. Медленнее и больше AOT. Нужна уровню очистки «Высокий» (Настройки → Инструменты → Качество очистки).';

  @override
  String get modelCtd => 'Буквы для очистки (comic-text-detector)';

  @override
  String get modelCtdInfo =>
      'Находит сами буквы, чтобы при очистке перерисовывались только они, а не рисунок вокруг. Нужна уровням очистки «Средний» и «Высокий». Около 2 с на страницу. Автор dmMaze, лицензия GPL-3.0; файл из EarthWL/hiyori-onnx.';

  @override
  String get modelVlm => 'Медленное распознавание (PaddleOCR-VL 1.8)';

  @override
  String get modelVlmInfo =>
      'Распознаёт английский, японский, корейский и китайский. На «Высоком» перечитывает сомнительные блоки, на «Ультра» — все блоки поддерживаемых языков. Занимает около 2,5 ГБ памяти. Автор PaddlePaddle, лицензия Apache-2.0.';

  @override
  String get modelVlmLegacyInfo =>
      'Предыдущая версия. После перехода на PaddleOCR-VL 1.8 её файлы можно удалить.';

  @override
  String get modelOcrEn => 'Английский';

  @override
  String get modelOcrEnInfo =>
      'Распознаёт английский текст (PaddleOCR). Нужна, если оригинал на английском.';

  @override
  String get modelOcrLatin =>
      'Латиница: французский, немецкий, испанский, португальский, польский и другие';

  @override
  String get modelOcrLatinInfo =>
      'Распознаёт латиницу с надстрочными знаками (PaddleOCR): французский, немецкий, испанский, итальянский, нидерландский, португальский, польский, чешский, хорватский, венгерский, турецкий, шведский, датский, норвежский, финский, индонезийский, малайский, филиппинский, узбекский.';

  @override
  String get modelOcrEslav => 'Русский, украинский';

  @override
  String get modelOcrEslavInfo =>
      'Распознаёт русский и украинский текст (PaddleOCR, восточнославянская кириллица). Нужна, если оригинал на русском или украинском.';

  @override
  String get modelOcrCyrillic => 'Болгарский, сербский, казахский, монгольский';

  @override
  String get modelOcrCyrillicInfo =>
      'Распознаёт кириллицу с буквами этих языков: ѝ, ђ, љ, њ, ћ, џ, ә, қ, ө, ү и другими (PaddleOCR, кириллическая модель).';

  @override
  String get modelOcrKorean => 'Корейский';

  @override
  String get modelOcrKoreanInfo =>
      'Распознаёт корейский текст (PaddleOCR): манхва и вебтуны.';

  @override
  String get modelOcrChinese =>
      'Китайский (и крупный японский текст; второй чтец английского)';

  @override
  String get modelOcrChineseInfo =>
      'Распознаёт китайский текст (PaddleOCR). Для японского тоже нужна, вместе с manga-ocr: читает крупные заголовки и надписи. Для английского на «Среднем» и «Высоком» качестве распознавания читает каждый блок второй раз.';

  @override
  String get modelOcrJapanese => 'Японский (manga-ocr)';

  @override
  String get modelOcrJapaneseInfo =>
      'Распознаёт японский текст, в том числе вертикальный; обучена на манге. Работает вместе с китайской моделью.';

  @override
  String get modelOsd => 'Определение языка';

  @override
  String get modelOsdInfo =>
      'Определяет язык оригинала по буквам — для языка «Авто». Маленькая (3,7 МБ), работает на процессоре.';

  @override
  String get modelsCore => 'Основные (нужны всегда)';

  @override
  String get modelsLanguages => 'Распознавание текста по языкам';

  @override
  String get modelsLanguagesHelp =>
      'Скачайте только те языки, с которых переводите. Если модели не хватает, программа сама предложит скачать её перед переводом.';

  @override
  String get modelsExtra => 'Дополнительно';

  @override
  String get modelsTextPrep => 'Подготовка текста';

  @override
  String get modelsTextPrepHelp =>
      'Нейросети, которые перед распознаванием увеличивают мелкий текст. Нужна только та, что выбрана в «Распознавание → Подготовка мелкого текста».';

  @override
  String modelsNeeded(String language) {
    return 'Скачать нужные для «$language»';
  }

  @override
  String get modelsAll => 'Скачать все';

  @override
  String get modelsLevel => 'Скачать для уровня';

  @override
  String get modelsLevelSimple => 'Простой';

  @override
  String get modelsLevelMedium => 'Средний';

  @override
  String get modelsLevelHigh => 'Высокий';

  @override
  String get modelsLevelUltra => 'Ультра';

  @override
  String get modelsLevelInfo =>
      'Включает модели для выбранных уровней распознавания, подготовки мелкого текста и очистки, для комиксов и скриншотов. Перед скачиванием будет список и общий размер. Уровни задаются в разделах «Распознавание» и «Очистка».';

  @override
  String get modelsVerifyAll => 'Проверить все';

  @override
  String get modelsNothingNeeded => 'Всё нужное уже скачано';

  @override
  String memoryHave(String total, String free) {
    return 'Память устройства: всего $total, сейчас свободно $free.';
  }

  @override
  String memoryNeed(String need) {
    return 'Нынешним настройкам нужно около $need (программа и все нейросети шагов вместе).';
  }

  @override
  String get memoryTight =>
      'Нужно больше, чем свободно сейчас. Что может случиться: Windows начнёт переносить другие программы из памяти на диск — всё станет медленнее, браузер и игры могут подтормаживать, первая страница пойдёт дольше. Закройте лишние программы или выберите уровень попроще.';

  @override
  String get memoryShort =>
      'Почти вся память устройства. Что может случиться: работа пойдёт очень медленно (диск вместо памяти), компьютер может «подвиснуть», а программа — закрыться с ошибкой нехватки памяти. Выберите уровень или нейросети попроще.';

  @override
  String get memoryInfo =>
      'Каждый шаг (поиск текста, распознавание, подготовка мелкого текста, очистка, перевод) держит свою нейросеть в памяти, пока программа работает, поэтому их память складывается. Числа замерены на большой странице на процессоре; на видеокарте часть памяти берёт она.';

  @override
  String modelMemory(String size) {
    return 'память ≈ $size';
  }

  @override
  String modelsLevelMemory(String level, String size) {
    return '$level — нужно ≈ $size';
  }

  @override
  String get memoryShowNow => 'Показать память сейчас';

  @override
  String get memoryHideNow => 'Скрыть';

  @override
  String memoryNow(String app, String used, String total) {
    return 'Сейчас: программа $app, всё устройство занято $used из $total (обновляется раз в 5 с).';
  }

  @override
  String get memoryModelsLoaded => 'Модели загружены.';

  @override
  String get memoryUnload => 'Выгрузить модели';

  @override
  String get memoryUnloaded =>
      'Модели выгружены, память освобождена. Следующий шаг загрузит их снова (первая страница чуть дольше).';

  @override
  String get memoryUnloadBusy =>
      'Сейчас идёт работа — модели нужны. Они освободятся сами через 3 минуты после её конца.';

  @override
  String get memoryUnloadInfo =>
      'Пока программа работает, нейросети всех шагов (поиск текста, распознавание, подготовка мелкого текста, очистка, офлайн-перевод) держатся в памяти вместе — так следующая страница начинается сразу. Следующая модель предыдущую не выгружает. Через 3 минуты без работы программа отпускает их сама. Эта кнопка отпускает их сразу — например, перед игрой или другой тяжёлой программой.';

  @override
  String get memoryCriteria =>
      'Как считаю: обычный цвет — нужно меньше, чем свободно сейчас; жёлтый — больше, чем свободно (другим программам станет тесно); красный — больше 85 % всей памяти устройства.';

  @override
  String modelsSummary(String count, String total, String size) {
    return 'Скачано $count из $total · $size на диске';
  }

  @override
  String get modelsVerifyAllOk => 'Все скачанные модели в порядке';

  @override
  String modelsVerifyAllBad(String names) {
    return 'Повреждены: $names. Скачайте их заново.';
  }

  @override
  String get useGpuInfo =>
      'Поиск текста, распознавание и очистка считаются на видеокарте через DirectML — он встроен в Windows и работает с NVIDIA, AMD и Intel. На слабой или старой видеокарте может быть не быстрее процессора. Перевод это не ускоряет: он идёт на сервере переводчика.';

  @override
  String get gpuChecking => 'Проверяю видеокарту…';

  @override
  String get speedTestButton => 'Проверить скорость';

  @override
  String get speedTestTitle => 'Видеокарта или процессор';

  @override
  String speedTestNeedsModels(String models) {
    return 'Для проверки нужны модели: $models. Скачайте их в «Настройки → Модели».';
  }

  @override
  String speedTestRunning(String what) {
    return 'Замеряю тестовую страницу: $what… (около минуты)';
  }

  @override
  String get speedTestOnCpu => 'процессор';

  @override
  String get speedTestOnGpu => 'видеокарта';

  @override
  String speedSeconds(String n) {
    return '$n с';
  }

  @override
  String speedTestCpu(String time) {
    return 'Процессор: $time на страницу';
  }

  @override
  String speedTestGpu(String time) {
    return 'Видеокарта: $time на страницу';
  }

  @override
  String speedTestCpuFailed(String reason) {
    return 'Процессор: ошибка ($reason)';
  }

  @override
  String speedTestGpuFailed(String reason) {
    return 'Видеокарта: не справилась ($reason)';
  }

  @override
  String get speedTestGpuFaster => 'Видеокарта быстрее — лучше считать на ней.';

  @override
  String get speedTestCpuBetter =>
      'Процессор не медленнее видеокарты — включать её не нужно.';

  @override
  String speedTestSmallGain(String percent) {
    return 'Видеокарта быстрее всего на $percent % — разница небольшая, хватит и процессора.';
  }

  @override
  String get speedTestGpuFailedVerdict =>
      'На этой видеокарте модели работают с ошибками — программа будет считать на процессоре.';

  @override
  String speedTestReport(String path) {
    return 'Отчёт для разработчика сохранён: $path';
  }

  @override
  String get speedTestUseGpu => 'Включить видеокарту';

  @override
  String get speedTestKeepCpu => 'Оставить процессор';

  @override
  String get speedTestUseGpuAnyway => 'Всё равно включить';

  @override
  String speedTestLast(String cpu, String gpu) {
    return 'Последняя проверка: процессор $cpu, видеокарта $gpu на страницу.';
  }

  @override
  String get speedTestLastFailed =>
      'Последняя проверка: видеокарта не справилась, считает процессор.';

  @override
  String gpuFallback(String models) {
    return 'Видеокарта не справилась: $models. Эти шаги дальше считаются на процессоре, перевод продолжается. Программа это запомнила и в следующий раз сразу запустит их на процессоре (Настройки → Общие).';
  }

  @override
  String get gpuFallbackHint =>
      'Если это повторяется, выключите видеокарту. Чтобы помочь исправить, соберите отчёт об ошибке и пришлите его разработчику.';

  @override
  String speedTestPartial(String models) {
    return 'Эти шаги на этой видеокарте не работают и считаются на процессоре (время видеокарты это уже учитывает): $models.';
  }

  @override
  String gpuCpuModelsNote(String models) {
    return 'Не работают на этой видеокарте, поэтому считаются на процессоре: $models.';
  }

  @override
  String get gpuCpuModelsRetry => 'Попробовать снова';

  @override
  String gpuFallbackOcr(String language) {
    return 'распознавание текста ($language)';
  }

  @override
  String get gpuTurnOff => 'Выключить видеокарту';

  @override
  String gpuFound(String cards) {
    return 'Работает: $cards. Считает самая мощная.';
  }

  @override
  String get gpuOnlyIntegrated =>
      'Это видеокарта, встроенная в процессор: она редко быстрее самого процессора.';

  @override
  String gpuOldDrivers(String cards) {
    return 'Старые драйверы: $cards. Если будут ошибки, обновите их с сайта производителя.';
  }

  @override
  String get gpuNotUsableTitle => 'Видеокарту использовать нельзя';

  @override
  String gpuNoCard(String names) {
    return 'Видеокарта не найдена, только стандартный видеодрайвер Windows ($names).';
  }

  @override
  String gpuDirectmlFailed(String reason) {
    return 'Пробный расчёт на видеокарте не удался: $reason';
  }

  @override
  String get gpuNotUsableTail =>
      'Расчёты останутся на процессоре: это работает на любом компьютере, просто медленнее. Если видеокарта есть, обновите её драйвер и попробуйте снова.';

  @override
  String get testModeInfo =>
      'Пока режим включён, для каждой обработанной страницы сохраняются её шаги: найденные рамки, распознанный текст, запрос к переводчику (без ключа), маска, очистка и итог. Нажатия и правки (шрифт, интервал) не записываются. Короткий журнал программа ведёт всегда.\n\nЕсли что-то пошло не так:\n1. Включите режим.\n2. Повторите то же действие.\n3. Нажмите «Собрать отчёт об ошибке».\n4. Отправьте архив разработчику. Потом режим можно выключить.';

  @override
  String get bugReportInfo =>
      'Отчёт собирается и без режима тестирования: в архив попадают журнал и настройки (без ключей API). Если режим был включён — ещё и записи шагов последней обработки текстом (в том числе распознанный текст и перевод), без картинок.';

  @override
  String get extraContextInfo =>
      'Пишется один раз и отправляется переводчику с каждой страницей. Например: «Герои: Майя (девушка), кот Тимофей. Комедия. Друзья говорят на „ты“». Помогает с именами, родом и обращениями.';

  @override
  String get sendPageImageInfo =>
      'Модель видит рисунок и лучше понимает, кто говорит и что происходит. Картинка всей страницы уходит на сервер переводчика; запрос дороже, а модель должна уметь работать с изображениями.';

  @override
  String get textPrepInfo =>
      'Кусочки страницы с мелким текстом (строки тоньше 20 точек) перед распознаванием увеличиваются; обычный текст не трогается. Без нейросети — мгновенно. Нейросети восстанавливают форму букв, но работают дольше (время — на слабом ноутбуке, для страницы-скриншота с мелким текстом): «Простой» — около 1 с, «Средний» — около 2 с (лучший на скриншотах манги), «Высокий» — около 15 с (лучший в целом, выбран для комиксов по умолчанию); с видеокартой быстрее. Для сайтов и игр лучше всего «Обычное ×1,5». Нужную модель программа предложит скачать.';

  @override
  String get hdStrategyField => 'Как очищать большие страницы';

  @override
  String get hdStrategyInfo =>
      'Нейросеть очистки обучена на небольших картинках.\n• Уменьшать (по умолчанию): копия страницы уменьшается до предела и очищается, а на страницу в полном размере переносятся только очищенные места. Быстро.\n• По фрагментам: куски вокруг текста очищаются в полном размере. Точнее на больших страницах, но медленнее.\n• Исходный размер: вся страница целиком. Самое медленное, нужно много памяти.';

  @override
  String get resizeLimitInfo =>
      'Длинная сторона уменьшенной копии в точках. Больше — аккуратнее, но медленнее. 960 — как в оригинале.';

  @override
  String get cropMarginInfo =>
      'Сколько фона вокруг текста берётся во фрагмент: нейросети нужно видеть, что дорисовывать.';

  @override
  String get cropTriggerInfo =>
      'Страницы меньше этого размера (по длинной стороне) очищаются целиком, а не по фрагментам.';

  @override
  String get fontSizeInfo =>
      'Программа сама подбирает размер шрифта, чтобы перевод поместился в пузырь, — в этих пределах. Если не помещается даже наименьший, страница может увеличиться (раздел «Увеличение»).';

  @override
  String get lineSpacingInfo =>
      '1 — обычный интервал, 1,5 — в полтора раза больше. Для отдельного пузыря можно задать свой в «Оформлении текста».';

  @override
  String get outlineWidthInfo =>
      'Обводка — светлая (или тёмная) кайма вокруг букв, чтобы текст читался поверх рисунка. Толщина — в точках с каждой стороны буквы.';

  @override
  String get imageFormatInfo =>
      '«Как у исходника» — в том же формате, что и оригинал. PNG — без потерь, но файлы больше; JPG и WEBP — меньше, с небольшой потерей качества.';

  @override
  String get webtoonMode => 'Вебтун';

  @override
  String get webtoonModeHelp =>
      'Все страницы одной лентой, как читают вебтуны. Пузырь, разрезанный краем страницы, переводится и очищается целиком. Колесо — прокрутка, Ctrl + колесо — масштаб.';

  @override
  String get mouseWheelStrip => 'Вебтун: прокрутка ленты; с Ctrl — масштаб';

  @override
  String get exportStrip => 'Лента вебтуна';

  @override
  String get exportStripPages => 'По страницам';

  @override
  String get exportStripSingle => 'Одной картинкой';

  @override
  String get exportStripSlices => 'Нарезать заново';

  @override
  String get exportSliceHeight => 'Высота части, px';

  @override
  String get exportStripHelp =>
      'Разрез проходит по ровной строке рядом с этой высотой (между кадрами), а не через пузырь. Картинки выше, чем допускают JPEG или WebP, сохраняются в PNG.';

  @override
  String get exportStripSingleHelp =>
      'Все страницы (каждой главы) одна под другой в одной картинке. Очень длинная картинка сохраняется в PNG.';

  @override
  String get secretShowSaved => 'Показать ключ';

  @override
  String get secretHideSaved => 'Скрыть ключ';

  @override
  String get secretCopy => 'Копировать';

  @override
  String get secretGetKey => 'Получить ключ';

  @override
  String get pluginMoreSettings => 'Дополнительно';

  @override
  String get secretCopied => 'Ключ скопирован';

  @override
  String get formatPsd => 'PSD (слои для Photoshop)';

  @override
  String get exportPsdHelp =>
      'Каждая страница — файл Photoshop: страница как была, очищенные места и перевод редактируемыми текстовыми слоями. Очищенные страницы сохраняются в PNG.';

  @override
  String get exportPsdPagesOnly => 'PSD сохраняются по страницам.';

  @override
  String psdImportForeign(String name) {
    return '$name: этот PSD сделан не в Comic Translate. Видимые слои с картинкой склеены в страницу, текстовые слои стали редактируемым текстом.';
  }

  @override
  String psdImportUnsupported(String name, String features) {
    return '$name: часть возможностей Photoshop не переносится ($features); страница может выглядеть немного иначе.';
  }

  @override
  String get psdFeatureSmartObjects => 'смарт-объекты';

  @override
  String get psdFeatureMasks => 'маски';

  @override
  String get psdFeatureClipping => 'обтравочные маски';

  @override
  String get psdFeatureAdjustments => 'корректирующие слои';

  @override
  String get psdFeatureBlendModes => 'режимы наложения';

  @override
  String get psdFeatureOpacity => 'непрозрачность слоёв';

  @override
  String get splitWords =>
      'Разделить слипшиеся слова на этой странице или выбранных страницах (английский): «REALLIFE» станет «REAL LIFE»';

  @override
  String get splitWordsBlock =>
      'Разделить слипшиеся слова в этом пузыре (английский)';

  @override
  String splitWordsDone(String count) {
    return 'Разделено слов: $count. Отменить — Ctrl+Z.';
  }

  @override
  String get splitWordsNone =>
      'Слипшихся слов не найдено (проверяется только английский текст).';

  @override
  String get splitWordsMissing =>
      'В папке программы нет словаря (data\\flutter_assets\\assets\\dict).';

  @override
  String get splitGluedWords =>
      'Разделять слипшиеся английские слова сразу после распознавания';

  @override
  String get splitGluedWordsInfo =>
      'На очень мелком тексте распознавание часто читает два слова как одно: «REALLIFE», «MYINSTINCTS». Слова, которых нет в словаре, делятся на слова из словаря; буквы не меняются. То же делает кнопка в панели «Текст» — для страницы или одного пузыря.';

  @override
  String get checkLines => 'Проверять строки перед распознаванием';

  @override
  String get checkLinesInfo =>
      'Только для комиксов. На плотном тексте (стена текста, текст поверх рисунка, скрин с абзацами) программа иногда принимает несколько строк за одну и читает лишь слово-другое. Быстрая проверка находит такие блоки, и нейросеть «Поиск строк текста (PP-OCR)» находит их строки заново: около 1–7 с на странице, где это нужно. Обычные пузыри не меняются, японские вертикальные колонки тоже. Обычно держите включённой. Выключать стоит, если на какой-то странице с проверкой текст распознаётся хуже, чем без неё (сравните «Распознать» с ней и без неё и напишите автору), или если страницы — обычные комиксы без плотного текста и важна каждая секунда.';

  @override
  String get contentSwitchedHint =>
      'Рамки на этой странице найдены в прежнем режиме. Новый режим заработает, когда текст будет найден заново.';

  @override
  String get findTextAgain => 'Найти текст заново';

  @override
  String get textPrepSeconds => 'Время нейросети на страницу';

  @override
  String get textPrepSecondsDefault => '1 мин (по умолчанию)';

  @override
  String minutesShort(String value) {
    return '$value мин';
  }

  @override
  String get noTimeLimit => 'Без ограничения';

  @override
  String get textPrepSecondsInfo =>
      'Сколько нейросеть может увеличивать мелкий текст на одной странице. Сначала она берёт самый мелкий текст; что не успела — увеличивается обычным способом: мгновенно, качество чуть ниже. На слабом ноутбуке «Высокий» тратит около 4 минут на миллион точек: скрин манги — 20–60 с, страница, сплошь покрытая мелким текстом, — 10 минут и больше. Если качество важнее времени (например, отходите попить чай) — поставьте больше или «Без ограничения». На видеокарте нейросеть успевает больше за то же время.';

  @override
  String get modelLines => 'Поиск строк текста (PP-OCR)';

  @override
  String get modelLinesInfo =>
      'Находит строки обычного текста для «Сайтов и игр»: скриншоты, игры, визуальные новеллы. В «Комиксах» помогает читать плотный текст (см. «Проверять строки»). Небольшая и быстрая.';

  @override
  String get modelW2xCunet => 'waifu2x CUNet (уровень «Простой»)';

  @override
  String get modelW2xCunetInfo =>
      'Быстрая нейросеть, увеличивает мелкий текст в 2 раза перед распознаванием. Около 1 с на страницу-скриншот. Лицензия MIT (nagadomi, waifu2x).';

  @override
  String get modelW2xSwin => 'waifu2x Swin-UNet (уровень «Средний»)';

  @override
  String get modelW2xSwinInfo =>
      'Увеличивает мелкий текст в 2 раза перед распознаванием; лучшая в опыте на скриншотах манги. Около 2 с на страницу-скриншот. Лицензия MIT (nagadomi, waifu2x).';

  @override
  String get modelFatality => 'Fatality Comix (уровень «Высокий»)';

  @override
  String get modelFatalityInfo =>
      'Убирает типографский растр и увеличивает мелкий текст; лучшая на уменьшенных страницах комиксов, но медленная (около 15 с на страницу-скриншот). Автор Twittman, лицензия CC-BY-NC-SA 4.0: только некоммерческое использование. Переведена в ONNX этим проектом.';

  @override
  String get downloadNetworkFailed =>
      'Не удалось скачать модель: связь с сайтом моделей обрывается (4 попытки). Проверьте интернет и попробуйте ещё раз — скачивание продолжится с того места, где остановилось. Если сайт недоступен, скачайте файлы на другом компьютере и добавьте их кнопкой «Импорт с диска…» в разделе «Модели».';

  @override
  String panelHide(String name) {
    return 'Скрыть: $name';
  }

  @override
  String panelShow(String name) {
    return 'Показать: $name';
  }

  @override
  String get panelPages => 'Страницы';

  @override
  String get panelTools => 'Инструменты';

  @override
  String get pageGridOpen => 'Все страницы на всё окно';

  @override
  String pageGridTitle(String count) {
    return 'Все страницы ($count)';
  }

  @override
  String pageGridPicked(String count) {
    return 'Отмечено: $count';
  }

  @override
  String get pageGridPickAll => 'Отметить все';

  @override
  String get pageGridPickNone => 'Снять отметки';

  @override
  String get pageGridClose => 'Закрыть';

  @override
  String get pageGridHint =>
      'Щелчок отмечает страницу для шагов (Найти текст, Распознать, Перевести…), перетаскивание переставляет её, двойной щелчок открывает. Esc — закрыть.';

  @override
  String get pageGridLocked =>
      'Пока идёт перевод, переставлять страницы нельзя.';

  @override
  String get contentKind => 'Что переводим';

  @override
  String get contentKindInfo =>
      'Комиксы: программа ищет пузыри и подписи. Сайты и игры: ищет строки обычного текста (скриншоты, игры, визуальные новеллы, экран телефона).';

  @override
  String get contentComics => 'Комиксы';

  @override
  String get contentComicsHelp => 'пузыри и подписи';

  @override
  String get contentScreens => 'Сайты и игры';

  @override
  String get contentScreensHelp =>
      'строки обычного текста: скриншоты, игры, визуальные новеллы';

  @override
  String get detectorScreens => 'Поиск текста (сайты и игры)';

  @override
  String tinyTextTryHigh(String px) {
    return 'Очень мелкий текст (строки около $px точек): возможны ошибки. Включите уровень «Высокий» в «Настройки → Распознавание → Подготовка мелкого текста» и распознайте заново — или сделайте снимок крупнее.';
  }

  @override
  String tinyTextLarger(String px) {
    return 'Очень мелкий текст (строки около $px точек): возможны ошибки даже после нейросети. Сделайте снимок крупнее — увеличьте масштаб страницы или окна перед скриншотом.';
  }

  @override
  String get chatTitle => 'Обмен с чатом';

  @override
  String get chatModeBoth => 'Распознать и перевести';

  @override
  String get chatModeRecognize => 'Распознать';

  @override
  String get chatModeTranslate => 'Перевести';

  @override
  String chatPieces(int count, int pages) {
    return 'Пузырей с текстом: $count, страниц: $pages';
  }

  @override
  String get chatNoPieces =>
      'Нечего отправлять: сначала найдите текст (а чтобы переводить — и распознайте его).';

  @override
  String get chatSheets => 'Листы';

  @override
  String get chatGroupingSize => 'сколько поместится';

  @override
  String get chatGroupingCount => 'по количеству';

  @override
  String get chatPerSheet => 'Пузырей на листе';

  @override
  String get chatSheetSize => 'Размер листа';

  @override
  String get chatSheetPerPage => 'Каждая страница с нового листа';

  @override
  String get chatContextImage => 'Картинка страницы';

  @override
  String get chatContextOff => 'не отправлять';

  @override
  String get chatContextSeparate => 'отдельной картинкой';

  @override
  String get chatContextOnSheet => 'на листе';

  @override
  String get chatGroups => 'Свои листы';

  @override
  String get chatGroupsHint => 'например 1-4, 5-6';

  @override
  String chatGroupsError(String part, int count) {
    return 'Непонятно: «$part». Номера пузырей от 1 до $count, например 1-4, 5-6.';
  }

  @override
  String get chatStep1 => '1. Отправьте в чат';

  @override
  String get chatStep1Help =>
      '«Копировать для чата» (на телефоне — «Отправить в чат») передаёт инструкцию и картинки вместе. Или по шагам: скопируйте картинки и вставьте их в чат (Ctrl+V), затем инструкцию, и отправьте.';

  @override
  String get chatStep1TextHelp =>
      'Скопируйте инструкцию вместе с текстом, вставьте в чат (Ctrl+V) и отправьте.';

  @override
  String get chatPreparing => 'Готовлю картинки…';

  @override
  String chatExportFailed(String error) {
    return 'Не удалось подготовить файлы: $error';
  }

  @override
  String chatCopyPictures(int count) {
    return 'Копировать картинки ($count)';
  }

  @override
  String get chatCopyPrompt => 'Копировать инструкцию';

  @override
  String get chatCopyOne => 'Скопировать только эту картинку';

  @override
  String get chatShowPrompt => 'Инструкция для чата';

  @override
  String get chatOpenFolder => 'Открыть папку';

  @override
  String chatCopiedPictures(int count) {
    return 'Скопировано картинок: $count. Вставьте их в чат: Ctrl+V.';
  }

  @override
  String chatCopiedOne(String name) {
    return 'Скопировано: $name. Вставьте в чат: Ctrl+V.';
  }

  @override
  String get chatCopiedPrompt =>
      'Инструкция скопирована. Вставьте её в чат: Ctrl+V.';

  @override
  String get chatCopyText => 'Копировать текст';

  @override
  String get chatSheetLayout => 'Раскладка баблов';

  @override
  String get chatLayoutGrid => 'Сетка';

  @override
  String get chatLayoutColumn => 'Столбец';

  @override
  String get chatLayoutRow => 'Ряд';

  @override
  String get chatCopyPlain => 'Копировать без номеров';

  @override
  String get chatCopiedPlain =>
      'Текст скопирован без номеров. Каждый бабл на отдельной строке.';

  @override
  String get chatPasteOrdered => 'Вставить по порядку';

  @override
  String get chatOrderedHelp =>
      'Вставьте по одной строке перевода на бабл. Сверьте пары перед вставкой. Ответы для этих баблов будут заменены.';

  @override
  String chatOrderedCount(int lines, int expected) {
    return 'Строк: $lines из $expected';
  }

  @override
  String get chatOrderedMissing => 'Нет перевода';

  @override
  String get chatOrderedInsert => 'Вставить в ответ';

  @override
  String get chatCopiedText =>
      'Текст скопирован (только строки с метками). Вставьте его в чат: Ctrl+V.';

  @override
  String chatPagesAll(int count) {
    return 'Все страницы ($count)';
  }

  @override
  String chatPageOnly(int page, int count) {
    return 'Страница $page ($count)';
  }

  @override
  String chatPicturePages(String pages) {
    return 'стр. $pages';
  }

  @override
  String chatClipboardOffer(int found, int total) {
    return 'В буфере ответ чата: $found из $total. Вставить?';
  }

  @override
  String get chatClipboardPaste => 'Вставить';

  @override
  String get glossaryMenu => 'Словарь имён и терминов…';

  @override
  String get glossaryTitle => 'Словарь имён и терминов';

  @override
  String glossaryButton(int count) {
    return 'Словарь ($count)';
  }

  @override
  String get glossaryHelp =>
      'Как переводить имена и слова в этом проекте. Одна строка — одно слово: Kai --> Кай. Любая другая строка — пояснение для перевода (например: «Senpai не переводить», «Герои говорят друг другу „ты“»). Строки с # — ваши заметки, они никуда не уходят.\n\nСловарь хранится в проекте. Он уходит в инструкцию для чата (там — только слова, которые есть в тексте) и переводчику через сеть (OpenRouter и другие); офлайн-переводчик его не учитывает. Чат может предложить новые имена — их можно добавить одной кнопкой в окне обмена.';

  @override
  String get glossaryHint =>
      'Kai --> Кай\nSenpai --> семпай\nГерои говорят друг другу «ты».';

  @override
  String glossaryCounts(int words, int notes) {
    return 'Слов: $words, пояснений: $notes';
  }

  @override
  String get glossaryLoad => 'Загрузить из txt…';

  @override
  String get glossarySave => 'Сохранить в txt…';

  @override
  String glossarySaved(String path) {
    return 'Сохранено: $path';
  }

  @override
  String get textExportMenu => 'Выгрузить текст…';

  @override
  String get textExportTitle => 'Выгрузить текст';

  @override
  String get textExportHelp =>
      'Диалоги страниц обычным текстом: оригинал, перевод или оба. Можно сохранить себе или приложить в чат как контекст. Метки — те же, что в обмене с чатом (ALL.txt).';

  @override
  String textExportAllPages(String count) {
    return 'Пусто — все страницы ($count)';
  }

  @override
  String textExportSomePages(String count) {
    return 'Страниц: $count';
  }

  @override
  String get textExportWhat => 'Что:';

  @override
  String get textExportOriginal => 'Оригинал';

  @override
  String get textExportTranslation => 'Перевод';

  @override
  String get textExportBoth => 'Оба';

  @override
  String get textExportTwoFiles =>
      'Два файла: …_original.txt и …_translation.txt (выберите папку).';

  @override
  String get textExportLabels => 'Метки перед строками: [01-003]';

  @override
  String get textExportSpeakers => 'Кто говорит: [m] [f] [n]';

  @override
  String get textExportHeadings => 'Заголовки страниц';

  @override
  String get textExportHeading => 'Заголовок';

  @override
  String textExportHeadingHelp(String number, String name) {
    return '$number — номер страницы, $name — имя её файла. Например: --- $number ---';
  }

  @override
  String get textExportPage => 'Страница';

  @override
  String get textExportPreview => 'Как будет выглядеть';

  @override
  String get textExportEmpty => '(текста нет)';

  @override
  String get textExportCopy => 'Копировать';

  @override
  String get textExportCopyShown => 'Копировать показанный';

  @override
  String get textExportCopied => 'Скопировано. Вставьте: Ctrl+V.';

  @override
  String get textExportSave => 'Сохранить…';

  @override
  String textExportSaved(String paths) {
    return 'Сохранено:\n$paths';
  }

  @override
  String get textExportCopyRequest => 'Копировать с просьбой перевести';

  @override
  String textExportCopiedRequest(String language) {
    return 'Скопировано: просьба перевести на $language и оригинал с метками. Вставьте в чат: Ctrl+V. Ответ чата — в «Загрузить текст…».';
  }

  @override
  String get textImportMenu => 'Загрузить текст…';

  @override
  String get textImportTitle => 'Загрузить текст';

  @override
  String get textImportHelp =>
      'Вставьте ответ чата на выгруженный текст или откройте txt-файл. Строки находят свои пузыри по меткам [02-003]; пузыри без ответа остаются как есть. Метка — номер страницы и пузыря сейчас: если после выгрузки страницы переставляли или рамки удаляли, проверьте список «Что изменится».';

  @override
  String get textImportTarget => 'Куда:';

  @override
  String get textImportToTranslation => 'Перевод';

  @override
  String get textImportToOriginal => 'Распознанный текст';

  @override
  String get textImportArrowHint =>
      'Строка «оригинал --> перевод» заполняет и текст, и перевод.';

  @override
  String get textImportAnswer => 'Ответ чата или текст файла';

  @override
  String get textImportPaste => 'Вставить из буфера';

  @override
  String get textImportOpen => 'Открыть txt…';

  @override
  String get textImportChanges => 'Что изменится';

  @override
  String textImportSummary(String answered, String changed, String missing) {
    return 'Ответов: $answered. Изменится пузырей: $changed. Без ответа: $missing (останутся как есть).';
  }

  @override
  String textImportUnknown(String labels) {
    return 'Таких пузырей нет: $labels';
  }

  @override
  String get textImportNoLabels =>
      'В тексте нет меток вида [01-003]. Выгрузите текст с галочкой «Метки перед строками» и попросите чат сохранить метки.';

  @override
  String get textImportNothing => 'Ничего не изменится: всё как в пузырях.';

  @override
  String get textImportEmpty =>
      'Вставьте сюда текст — здесь появится, что изменится.';

  @override
  String get textImportApply => 'Применить';

  @override
  String textImportApplied(String count) {
    return 'Изменено пузырей: $count. Отменить: Ctrl+Z.';
  }

  @override
  String get findInsidePicked => 'Найти блоки внутри каждого выбранного';

  @override
  String get keyCopyLook => 'Копировать оформление выбранного пузыря';

  @override
  String get keyPasteLook =>
      'Вставить оформление в выбранные пузыри (части — как отмечено в «Применить к другим…»)';

  @override
  String lookCopied(String number) {
    return 'Оформление пузыря $number скопировано. Ctrl+Shift+V — вставить в выбранные пузыри.';
  }

  @override
  String get lookNothingCopied =>
      'Сначала скопируйте оформление пузыря: Ctrl+Shift+C.';

  @override
  String lookPasted(String count) {
    return 'Оформление вставлено в пузыри: $count. Отменить: Ctrl+Z.';
  }

  @override
  String get lookMixed => 'разные';

  @override
  String get mergePicked => 'Объединить в один пузырь';

  @override
  String get autoLookButton => 'Авто…';

  @override
  String get autoLookMenu => 'Авто оформление по оригиналу…';

  @override
  String get autoLookTitle => 'Авто оформление по оригиналу';

  @override
  String get autoLookHelp =>
      'Программа смотрит на буквы оригинала: подбирает самый похожий шрифт, ставит размер как в оригинале, а цвет, жирный, курсив и обводку возвращает к автоматическим — они берутся с оригинала (жирный, курсив и обводка — если в настройках включено «Оформление как в оригинале»). Пузыри, где буквы оригинала не измерены (очень мелкий текст или распознано через чат без замера), шрифт и размер не меняют.';

  @override
  String get autoLookColours => 'Цвет, жирный, курсив, обводка — с оригинала';

  @override
  String get autoLookEach => 'Каждому пузырю свой шрифт';

  @override
  String get autoLookOne => 'Один шрифт на все';

  @override
  String autoLookThisBubble(String number) {
    return 'Этот пузырь ($number)';
  }

  @override
  String get autoLookWorking => 'Подбираю оформление…';

  @override
  String autoLookDone(String count) {
    return 'Оформление изменено у пузырей: $count. Отменить: Ctrl+Z.';
  }

  @override
  String autoLookUnmeasured(String count) {
    return 'Без замера букв оригинала (шрифт и размер не менялись): $count.';
  }

  @override
  String get pickArea => 'Выбрать все пузыри внутри прямоугольника';

  @override
  String get mousePickArea => 'Shift + перетаскивание по пустому месту';

  @override
  String get pickAllBlocks => 'Выбрать все пузыри страницы';

  @override
  String get pickHint =>
      'Несколько пузырей сразу: Ctrl+щелчок — добавить или убрать пузырь, Shift+щелчок — все подряд до него (на странице и в этом списке).';

  @override
  String pickedCount(String count) {
    return 'Выбрано пузырей: $count';
  }

  @override
  String pickedHelp(String number) {
    return 'Всё ниже меняется сразу у всех выбранных пузырей. Показано оформление пузыря $number.';
  }

  @override
  String get recognizePicked => 'Распознать выбранные заново';

  @override
  String get translatePicked => 'Перевести выбранные заново';

  @override
  String get deletePicked => 'Удалить выбранные рамки (Delete)';

  @override
  String get unpick => 'Снять выбор (Esc)';

  @override
  String get lookApply => 'Применить к другим…';

  @override
  String lookApplyTitle(String number) {
    return 'Оформление пузыря $number — другим пузырям';
  }

  @override
  String get lookApplyWhat => 'Что перенести';

  @override
  String get lookApplyWhere => 'Куда';

  @override
  String get lookApplyNote =>
      'Рамка текста, поворот по умолчанию и выделенные слова остаются у каждого пузыря свои.';

  @override
  String lookScopePicked(String count) {
    return 'Выбранные пузыри ($count)';
  }

  @override
  String lookScopePage(String count) {
    return 'Все пузыри этой страницы ($count)';
  }

  @override
  String lookScopePickedPages(String count) {
    return 'Все пузыри выбранных страниц ($count)';
  }

  @override
  String lookScopeAll(String count) {
    return 'Все пузыри всех страниц ($count)';
  }

  @override
  String lookApplyDone(String count) {
    return 'Оформление изменено у пузырей: $count. Отменить: Ctrl+Z (на каждой странице отдельно).';
  }

  @override
  String get lookPartEmphasis => 'Жирный, курсив, подчёркнутый';

  @override
  String get lookPartFit => 'Перенос и форма пузыря';

  @override
  String get lookPartSize => 'Размер (свой или как в оригинале)';

  @override
  String textImportFileError(String error) {
    return 'Не удалось прочитать файл: $error';
  }

  @override
  String get glossaryApply => 'Готово';

  @override
  String get chatNewTerms =>
      'Чат предлагает добавить в словарь (имена; как персонажи обращаются друг к другу):';

  @override
  String get chatNewTermsAdd => 'Добавить в словарь';

  @override
  String chatNewTermsAdded(int count) {
    return 'Добавлено в словарь: $count';
  }

  @override
  String get chatStyles => 'Стиль перевода:';

  @override
  String get chatStylesOwn => 'Свои стили и инструкции';

  @override
  String get styleNone => 'Без стиля';

  @override
  String get styleLiteral => 'Дословно';

  @override
  String get styleLively => 'Живо, разговорно';

  @override
  String get styleSoften => 'Смягчить грубости';

  @override
  String get styleKeepSwearing => 'Грубости как в оригинале';

  @override
  String get styleHonorifics => 'Сохранить -сан/-кун';

  @override
  String get styleOwn => 'Свой стиль';

  @override
  String get chatStylesTitle => 'Стили перевода';

  @override
  String get chatStylesHelp =>
      'Выбранные стили добавляются в инструкцию для чата и уходят переводчику через сеть (OpenRouter и другие). Свой стиль: название — для списка, а что просить — по-английски (так чаты понимают лучше).';

  @override
  String get chatOwnStyleName => 'Название';

  @override
  String get chatOwnStyleText => 'Что просить (по-английски)';

  @override
  String get chatOwnStyleAdd => 'Добавить свой стиль';

  @override
  String get chatOwnStyleDelete => 'Удалить стиль';

  @override
  String get chatSharedTexts => 'Общий текст для всех режимов';

  @override
  String get chatSharedTextsHelp =>
      'Вписанное в txt-файлы остаётся при смене режима: «Распознать», «Перевести» и «Распознать и перевести» работают с одними и теми же файлами. Если выключить, у каждого режима свои чистые заготовки.';

  @override
  String get speakerLabel => 'Кто говорит';

  @override
  String get speakerInfo =>
      'Помогает переводу выбрать род: «я пришёл» или «я пришла». Тег уходит в чат и переводчику через сеть (OpenRouter и другие); офлайн-переводчик его не учитывает.\n\nВ txt-файлах обмена тег стоит после метки: [01-003] [f] … — там его можно и поменять: [m] — мужчина, [f] — женщина, [n] — без рода, [-] — убрать.';

  @override
  String get speakerMale => 'М';

  @override
  String get speakerFemale => 'Ж';

  @override
  String get speakerNeuter => 'Ср';

  @override
  String get speakerNoneTip => 'Не указано';

  @override
  String get speakerMaleTip => 'Мужчина';

  @override
  String get speakerFemaleTip => 'Женщина';

  @override
  String get speakerNeuterTip => 'Без рода: предмет, толпа, рассказчик';

  @override
  String get chatAnswerFromClipboard => 'Предлагать ответ из буфера';

  @override
  String get chatAnswerFromClipboardHelp =>
      'Вернулись в окно обмена, а в буфере ответ чата (строки с метками) — программа предложит вставить его.';

  @override
  String get chatCopyFailed =>
      'Не удалось скопировать: буфер обмена занят другой программой. Попробуйте ещё раз или откройте папку и перетащите файлы в чат.';

  @override
  String get chatStep2 => '2. Вставьте ответ чата';

  @override
  String get chatAnswerHint => '[01-003] текст';

  @override
  String get chatAnswerHintBoth => '[01-003] I\'M LATE! --> Я ОПОЗДАЛ!';

  @override
  String get chatPaste => 'Вставить из буфера';

  @override
  String get chatFromFiles => 'Взять из txt-файлов';

  @override
  String chatFromFilesInfoTranslate(String separator) {
    return 'Берёт ответ из txt-файлов в папке обмена (кнопка «Открыть папку» внизу). Файлы одинаковые во всех режимах и показывают, что сейчас в пузырях:\nALL.txt — [01-001] текст $separator перевод\nALL_original.txt — только текст, ALL_translation.txt — только перевод; page_01.txt… — то же по страницам.\nПравьте любые строки в любом файле и сохраните его: изменённое попадёт в пузырь, нетронутые строки ничего не меняют. [f] после метки — кто говорит. Можно и заменить всё содержимое ALL.txt ответом чата.\n\n«Перевести»: допишите перевод после «$separator» в ALL.txt или впишите его в ALL_translation.txt.';
  }

  @override
  String chatFromFilesInfoRecognize(String separator) {
    return 'Берёт ответ из txt-файлов в папке обмена (кнопка «Открыть папку» внизу). Файлы одинаковые во всех режимах и показывают, что сейчас в пузырях:\nALL.txt — [01-001] текст $separator перевод\nALL_original.txt — только текст, ALL_translation.txt — только перевод; page_01.txt… — то же по страницам.\nПравьте любые строки в любом файле и сохраните его: изменённое попадёт в пузырь, нетронутые строки ничего не меняют. [f] после метки — кто говорит. Можно и заменить всё содержимое ALL.txt ответом чата.\n\n«Распознать»: впишите или исправьте текст с картинки — перед «$separator» в ALL.txt или в ALL_original.txt. Заодно можно дать и перевод.';
  }

  @override
  String chatFromFilesInfoBoth(String separator) {
    return 'Берёт ответ из txt-файлов в папке обмена (кнопка «Открыть папку» внизу). Файлы одинаковые во всех режимах и показывают, что сейчас в пузырях:\nALL.txt — [01-001] текст $separator перевод\nALL_original.txt — только текст, ALL_translation.txt — только перевод; page_01.txt… — то же по страницам.\nПравьте любые строки в любом файле и сохраните его: изменённое попадёт в пузырь, нетронутые строки ничего не меняют. [f] после метки — кто говорит. Можно и заменить всё содержимое ALL.txt ответом чата.\n\n«Распознать и перевести»: нужны и текст с картинки, и перевод — в ALL.txt через «$separator» или по отдельности в ALL_original.txt и ALL_translation.txt.';
  }

  @override
  String get chatSheetPerPageOn =>
      'Включено «Каждая страница с нового листа» — на листах будут пузыри только одной страницы.';

  @override
  String get chatPromptAllPages =>
      'В инструкции остались пузыри всех страниц: её изменили вручную, или это прошлый обмен.';

  @override
  String chatUntranslated(String labels) {
    return 'Похоже, чат не перевёл: $labels';
  }

  @override
  String get chatUntranslatedAsk => 'Спросить ещё раз';

  @override
  String chatTooLong(String labels) {
    return 'Не помещаются в пузырь (буквы стали бы самыми мелкими): $labels';
  }

  @override
  String chatAskShorter(int count) {
    return 'Попросить короче ($count)';
  }

  @override
  String get chatCheckFit => 'Проверять, помещается ли перевод';

  @override
  String get chatCheckFitHelp =>
      'После вставки ответа программа примеряет переводы к пузырям и предлагает попросить чат сократить слишком длинные.';

  @override
  String get chatPreset => 'Заготовка инструкции';

  @override
  String get chatPresetStandard => 'Стандартная';

  @override
  String get chatPresetOwn => 'Своя (без названия)';

  @override
  String get chatPresetSave => 'Сохранить как заготовку…';

  @override
  String get chatPresetDelete => 'Удалить заготовку';

  @override
  String get chatPresetName => 'Название заготовки';

  @override
  String get chatPresetNameHelp => 'То же название — заготовка заменится.';

  @override
  String get chatAnswerMarks => 'Убирать вокруг ответа';

  @override
  String get chatAnswerMarksHelp =>
      'Через пробел. Убирается, только если стоит и в начале, и в конце оригинала или перевода; конец подбирается сам (« → »). Одиночная * не убирается: так чат выделяет слово.';

  @override
  String get chatAnswerMarksDefault => 'Вернуть стандартные';

  @override
  String chatFoundInPart(int found, int total) {
    return 'Найдено ответов в этой части: $found из $total';
  }

  @override
  String get chatPartPages => 'Страниц за раз';

  @override
  String get chatPartAll => 'все';

  @override
  String chatPartOf(int part, int parts, String pages) {
    return 'Часть $part из $parts · страницы $pages';
  }

  @override
  String get chatPartHelp =>
      '«Далее» запоминает ответы этой части и показывает следующую. «Применить» запишет ответы всех частей.';

  @override
  String get chatPartPick => 'Перейти к части';

  @override
  String chatPartItem(int part, String pages, int answered, int total) {
    return 'Часть $part · страницы $pages · ответов $answered из $total';
  }

  @override
  String get chatGalleryParts => 'Все части';

  @override
  String get chatPartsViewHelp =>
      'Картинки всех частей — только посмотреть. Копировать и отвечать — в самой части (список частей над окном).';

  @override
  String chatPartsPrepare(int count) {
    return 'Подготовить остальные части ($count)';
  }

  @override
  String get chatPartShown => 'открыта сейчас';

  @override
  String get chatPartNotPrepared =>
      'Ещё не подготовлена: картинки появятся при переходе к ней или по кнопке «Подготовить остальные части».';

  @override
  String get chatPartBack => 'Назад';

  @override
  String get chatPartNext => 'Далее';

  @override
  String chatRequestSize(int pieces, int chars) {
    return 'В запросе: пузырей — $pieces, знаков в инструкции — $chars';
  }

  @override
  String chatRequestBig(int size) {
    return 'Запрос большой: на длинных ответах чаты пропускают пузыри. Лучше отправлять частями — по $size стр.';
  }

  @override
  String get chatRequestSplit => 'Отправлять частями';

  @override
  String chatFoundOnPage(int page, int found, int total) {
    return 'Найдено ответов на странице $page: $found из $total';
  }

  @override
  String get chatOpenTxt => 'Открыть txt-файл…';

  @override
  String chatFound(int found, int total) {
    return 'Найдено ответов: $found из $total';
  }

  @override
  String chatFromFilesNote(String files) {
    return 'Взято из файлов: $files';
  }

  @override
  String chatMissing(String labels) {
    return 'Нет ответа: $labels';
  }

  @override
  String chatAccepted(int count, int total) {
    return 'Уже принято из прошлых ответов: $count из $total';
  }

  @override
  String get chatAskAgain => 'Ещё спросить';

  @override
  String get chatAskAgainInfo =>
      'Чат ответил на все пузыри, но где-то плохо (неверный перевод, ошибка при чтении с картинки)? Впишите сюда метки этих пузырей через запятую: 01-002, 03-005. Кнопка рядом подготовит короткий запрос только на них — их картинки и инструкцию. Отправьте его в тот же чат и вставьте ответ: новый ответ заменит старый у этих пузырей, ответы остальных пузырей сохранятся. Пузыри совсем без ответа добавляются сами.';

  @override
  String chatAskAgainWrong(String part) {
    return 'Это не метка: «$part»';
  }

  @override
  String chatAskAgainUnknown(String labels) {
    return 'Таких меток не было: $labels';
  }

  @override
  String chatResendMissing(int count) {
    return 'Дослать недостающее ($count)';
  }

  @override
  String chatResendAgain(int count) {
    return 'Спросить ещё раз ($count)';
  }

  @override
  String chatResendBoth(int count) {
    return 'Дослать и переспросить ($count)';
  }

  @override
  String chatRoundBanner(int count, String labels) {
    return 'Досылка: пузырей — $count ($labels). Картинки и инструкция здесь — только для них; ответ чата вставьте справа.';
  }

  @override
  String get chatRoundBack => 'Вернуться к полной выгрузке';

  @override
  String chatUnchanged(int count) {
    return 'Без изменений (как в пузырях сейчас): $count';
  }

  @override
  String chatUnknown(String labels) {
    return 'Таких не отправляли (пропущены): $labels';
  }

  @override
  String chatNoArrow(String sep, String labels) {
    return 'Без «$sep» (всё взято как перевод): $labels';
  }

  @override
  String chatRepeated(String labels) {
    return 'Ответ дан дважды (взят первый): $labels';
  }

  @override
  String get chatApply => 'Применить';

  @override
  String get chatApplyContinue => 'Применить и продолжить';

  @override
  String chatApplied(int count) {
    return 'Записано пузырей: $count';
  }

  @override
  String chatLost(String labels) {
    return 'Больше нет на странице (рамки удалены?): $labels';
  }

  @override
  String get chatButton => 'Чат';

  @override
  String get chatButtonHelp =>
      'Распознать и перевести с ChatGPT, Gemini, Claude… вручную, для выбранных страниц';

  @override
  String get chatMenuBoth => 'Распознать и перевести через чат…';

  @override
  String get chatMenuRecognize => 'Распознать через чат…';

  @override
  String get chatMenuTranslate => 'Перевести через чат…';

  @override
  String get chatMenuFolder => 'Открыть прошлую выгрузку…';

  @override
  String get chatHelpMenu => 'Справка по обмену с чатом…';

  @override
  String get chatHelpTooltip => 'Справка по обмену с чатом';

  @override
  String get chatHelpSettings => 'Справка по обмену с чатом';

  @override
  String get helpTitle => 'Справка';

  @override
  String get helpOpenElsewhere => 'Открыть в другой программе';

  @override
  String helpOpenFailed(String path) {
    return 'Не удалось открыть другой программой. Файл справки: $path';
  }

  @override
  String helpSaved(String path) {
    return 'Сохранено: $path';
  }

  @override
  String get chatNotExchangeFolder =>
      'В этой папке нет exchange.json — это не папка обмена.';

  @override
  String get stageExchange => 'Ждёт ответа чата';

  @override
  String get chatSettingsHelp =>
      'Кнопка «Чат» на главном экране работает при любых настройках. Чтобы «Перевести всё» само открывало обмен, выберите «Вручную через чат» в разделе «Переводчик» и/или в разделе «Распознавание».';

  @override
  String get chatTogether => 'Распознавать и переводить одним сообщением';

  @override
  String get chatTogetherHelp =>
      'Когда и то, и другое идёт через чат. Выключено: сначала распознавание, потом второй заход с текстом для перевода.';

  @override
  String get chatPicturesTitle => 'Картинки';

  @override
  String get chatImages => 'Что делать';

  @override
  String get chatImagesSheets => 'Листы (несколько пузырей на картинке)';

  @override
  String get chatImagesCrops => 'По картинке на каждый пузырь';

  @override
  String get chatImagesBoth => 'И то, и другое';

  @override
  String get chatImagesInfo =>
      'Листы удобнее отправлять: на одной картинке много пузырей, над каждым его метка. Отдельные картинки называются как метки (01-003.png) и лежат по папкам по заданному числу.';

  @override
  String get chatGroupingInfo =>
      'Сколько поместится: лист заполняется до своего размера. По количеству: на каждом листе одинаковое число пузырей. В окне обмена можно задать и свои листы, например 1-4, 5-6.';

  @override
  String get chatSheetSizePx => 'Размер листа (точек)';

  @override
  String get chatSheetSizeInfo =>
      'Самая длинная сторона листа. Чаты уменьшают большие картинки, и мелкие буквы перестают читаться; 1600 подходит большинству чатов.';

  @override
  String get chatContextInfo =>
      'Уменьшенная картинка всей страницы с подписанными рамками: помогает чату понять, кто говорит и что происходит. Работает и когда только переводим.';

  @override
  String get chatCropsPerFolder => 'Картинок в папке';

  @override
  String get chatAnswerTitle => 'Ответ';

  @override
  String get chatTextFiles => 'Текстовые файлы';

  @override
  String get chatTextFilesAll => 'ALL.txt на все страницы';

  @override
  String get chatTextFilesPages => 'Файл на каждую страницу';

  @override
  String get chatTextFilesBoth => 'И то, и другое';

  @override
  String get chatTextFilesInfo =>
      'Файлы с одной строкой на метку в папке обмена. Вставьте в них ответ чата и нажмите «Взять из txt-файлов»: сначала берётся ALL.txt, потом файлы страниц для того, чего не хватило.';

  @override
  String get chatPlaceholder => 'Текст для пузырей без ответа';

  @override
  String get chatPlaceholderHelp =>
      'Пусто — такие пузыри не меняются. Что-нибудь вроде ⟦пусто⟧ поможет их быстро найти.';

  @override
  String get chatPromptsTitle => 'Инструкции для чата';

  @override
  String chatPromptsHelp(String names) {
    return 'На английском: так чаты выполняют точнее. Вместо этих слов программа подставит языки, метки, текст с метками и то, что вы написали о комиксе: $names.';
  }

  @override
  String get chatPromptDefault => 'Вернуть стандартную';

  @override
  String chatCopySelected(int count) {
    return 'Копировать выбранные ($count)';
  }

  @override
  String chatSelectedElsewhere(int count) {
    return 'Ещё отмечено на других страницах: $count (с этой страницей не копируются)';
  }

  @override
  String get chatSelectAll => 'Выбрать все';

  @override
  String get chatSelectNone => 'Снять выбор';

  @override
  String get chatGalleryOpen => 'Раскрыть картинки крупно';

  @override
  String get chatGalleryPictures => 'Картинки';

  @override
  String get chatGalleryPieces => 'Пузыри и листы';

  @override
  String get chatPiecesHelp =>
      'Все пузыри по порядку. Щёлкните пузырь — с него начнётся новый лист; ещё раз — отменить.';

  @override
  String chatGroupsNow(String groups) {
    return 'Листы: $groups';
  }

  @override
  String get chatGroupsAuto => 'как задано в окне';

  @override
  String get chatGroupsClear => 'Убрать все разрывы';

  @override
  String get chatGroupsApply => 'Применить листы';

  @override
  String get chatNewSheetHere => 'Новый лист отсюда';

  @override
  String chatGroupsNumbers(String first, int count, String last) {
    return '1 = [$first] … $count = [$last]';
  }

  @override
  String get chatPromptChanged => 'Инструкция для чата (изменена на этот раз)';

  @override
  String get chatPromptUndo => 'Отменить мои правки';

  @override
  String get chatPromptTemplate => 'Изменить насовсем…';

  @override
  String get chatOneField => 'Одно поле';

  @override
  String get chatTwoFields => 'Два поля';

  @override
  String get chatOriginalField => 'Оригинал';

  @override
  String get chatTranslationField => 'Перевод';

  @override
  String get chatAnswerHintTranslation => '[01-003] перевод';

  @override
  String get chatApart => 'Оригинал и перевод двумя списками';

  @override
  String get chatApartHelp =>
      'Когда распознаём и переводим одним сообщением: чат пишет все оригиналы, потом ===, потом все переводы; ответ раскладывается по двум полям.';

  @override
  String get chatPromptBothApart => 'Распознать и перевести двумя списками';

  @override
  String get chatSplitFiles => 'Ещё и оригинал с переводом в отдельных файлах';

  @override
  String get chatSplitFilesHelp =>
      'Кроме ALL.txt пишутся ALL_original.txt (оригинал) и ALL_translation.txt (только перевод), так же для файлов страниц. Ответ берётся из того файла, который заполнен.';

  @override
  String get chatSeparator => 'Между оригиналом и переводом';

  @override
  String get chatSeparatorHelp =>
      'Любой знак, по умолчанию -->. Он попадёт в инструкцию для чата; обычные стрелки тоже понимаются.';

  @override
  String get textCase => 'Регистр';

  @override
  String get textCaseSource => 'Как в оригинале';

  @override
  String get textCaseUpper => 'ВСЕ ЗАГЛАВНЫЕ';

  @override
  String get textCaseNormal => 'Обычные буквы';

  @override
  String get textCaseInfo =>
      'Регистр перевода. «Как дал переводчик» (по умолчанию) — без изменений. «Как в оригинале» — где в пузыре оригинала заглавные (почти все комиксы), перевод тоже заглавными, иначе обычными буквами. «Обычные буквы» — перевод заглавными становится обычными предложениями. Или всё заглавными, или всё строчными. Для страницы или одного пузыря — кнопка «Аа» в панели «Текст».';

  @override
  String get matchSource => 'Оформление как в оригинале';

  @override
  String get matchSourceInfo =>
      'Программа смотрит на буквы оригинала и рисует перевод так же: жирным, где буквы заметно толще, чем в других пузырях страницы; курсивом, где они наклонены; с обводкой того же цвета у надписей и звуков поверх рисунка. Определяется при распознавании; у очень мелкого текста жирность и наклон не определяются. Выключите, чтобы оформление было одинаковым для всех пузырей.';

  @override
  String get hyphenate => 'Переносы по слогам';

  @override
  String get hyphenateInfo =>
      'Длинные русские слова можно переносить по слогам («пре-восходительство»). Перенос ставится только там, где без него текст пришлось бы заметно уменьшить.';

  @override
  String get shapeFit => 'Строки по форме пузыря';

  @override
  String get shapeFitInfo =>
      'Строки ложатся по овалу пузыря, как у леттеров: сверху и снизу короче, посередине длиннее; размер букв в пузыре один. Работает, когда в пузыре один кусок текста. Для одного пузыря — в его оформлении.';

  @override
  String get fontSuggest => 'Подобрать шрифт…';

  @override
  String get fontSuggestTitle => 'Похожие шрифты';

  @override
  String get fontSuggestHint =>
      'Текст пузыря нарисован каждым шрифтом набора и сравнён с буквами оригинала. Шрифт сам не меняется: выберите подходящий.';

  @override
  String get fontSuggestNoText =>
      'На странице нет распознанного текста: сначала нажмите «Распознать».';

  @override
  String fontSuggestTooSmall(int px, int min) {
    return 'Буквы оригинала на этой странице слишком мелкие, чтобы подобрать похожий шрифт: около $px точек, а нужно хотя бы $min. Сделайте снимок крупнее (сначала увеличьте масштаб страницы или окна).';
  }

  @override
  String get fontSuggestUnmeasured =>
      'Буквы оригинала здесь не сравнить: текст не распознан или он вертикальный.';

  @override
  String get fontSuggestForAll => 'Для всех пузырей';

  @override
  String get fontSuggestForBlock => 'Только для этого пузыря';

  @override
  String get fontSuggestOriginal => 'Оригинал';

  @override
  String get caseToggle =>
      'ЗАГЛАВНЫЕ ↔ обычные буквы на этой странице или выбранных страницах';

  @override
  String get caseToggleBlock => 'ЗАГЛАВНЫЕ ↔ обычные буквы в этом пузыре';

  @override
  String get sizeFromSource => 'Размер как в оригинале';

  @override
  String get sizeFromSourcePages =>
      'Размер букв как в оригинале на этой странице или выбранных страницах (в тесном пузыре меньше)';

  @override
  String get sizeFromSourceUnknown =>
      'Размер букв оригинала неизвестен: нажмите «Распознать» ещё раз.';

  @override
  String get styleResetPages =>
      'Сбросить оформление пузырей на этой странице или выбранных страницах';

  @override
  String get hyphenateBlock => 'Переносы';

  @override
  String get shapeFitBlock => 'По форме пузыря';

  @override
  String get fromSource => 'как в оригинале';

  @override
  String get textFit => 'Вписывание';

  @override
  String get showLookInPanel => 'Показывать оформление в панели';

  @override
  String get runBigger => 'Крупнее';

  @override
  String get runSmaller => 'Мельче';

  @override
  String get runClear => 'Убрать оформление выделенного';

  @override
  String get runHint =>
      'Выделите слово или знак в переводе — появятся кнопки, чтобы оформить его отдельно.';

  @override
  String get runAsBubble => 'Как у пузыря';

  @override
  String get outlineNone => 'Без обводки';

  @override
  String get lookPreset => 'Стиль';

  @override
  String get lookPresetNone => 'Без стиля';

  @override
  String get lookPresetSave => 'Сохранить оформление как стиль…';

  @override
  String get lookPresetName => 'Название стиля';

  @override
  String lookPresetUpdate(String name) {
    return 'Обновить стиль «$name» по этому пузырю';
  }

  @override
  String lookPresetDelete(String name) {
    return 'Удалить стиль «$name»';
  }

  @override
  String get lookPresetHelp =>
      'Стиль — набор оформления (шрифт, цвет, обводка, жирный…), который ставится одним щелчком на пузырь или слово. Изменили стиль — изменились все пузыри и слова с ним.';

  @override
  String get keyPaste => 'Вставить страницы из буфера обмена';

  @override
  String pastedPageName(String time) {
    return 'Вставка $time';
  }

  @override
  String get pasteNothing => 'В буфере обмена нет картинки или файлов';

  @override
  String get pasteBelow => 'Вставить из буфера под эту страницу';

  @override
  String get addBelow => 'Добавить файлы под эту страницу…';

  @override
  String repeatsTitle(String count) {
    return 'Уже добавлены: $count';
  }

  @override
  String get repeatsHint =>
      'Такие же картинки уже есть среди страниц. Отметьте те, что всё равно нужно добавить. Миниатюры: новый файл и страница, которая уже есть; щелчок по ним или по «Сравнить» покажет обе крупно.';

  @override
  String get repeatsCompare => 'Сравнить';

  @override
  String get repeatsCompareNew => 'Добавляемый файл';

  @override
  String repeatsComparePage(String number) {
    return 'Страница $number';
  }

  @override
  String get repeatsCompareAdding => 'Тоже добавляется';

  @override
  String repeatsSameAs(String number, String name) {
    return 'как страница $number «$name»';
  }

  @override
  String repeatsSameAsNew(String name) {
    return 'как «$name» из добавляемых';
  }

  @override
  String get repeatsSkipAll => 'Пропустить все';

  @override
  String repeatsAddPicked(String count) {
    return 'Добавить отмеченные ($count)';
  }

  @override
  String get repeatsAddAll => 'Всё равно добавить все';

  @override
  String repeatsLeft(String count) {
    return 'Повторы не добавлены: $count';
  }

  @override
  String get pageSort =>
      'Порядок страниц (страницы можно и перетаскивать мышкой)';

  @override
  String get pageMoveHandle => 'Переместить страницу';

  @override
  String chatPicturesInClipboard(int count) {
    return 'Картинок в буфере обмена: $count.';
  }

  @override
  String get chatPictureCopyFailed =>
      'Не удалось скопировать картинки. Можно отправить их кнопкой «Отправить в чат».';

  @override
  String get pageSortNameUp => 'По имени: А → Я';

  @override
  String get pageSortNameDown => 'По имени: Я → А';

  @override
  String get pageSortDateUp => 'По дате файла: старые сначала';

  @override
  String get pageSortDateDown => 'По дате файла: новые сначала';

  @override
  String get pageSortReverse => 'Перевернуть порядок';

  @override
  String get pageSortDone => 'Порядок страниц изменён';

  @override
  String get gridTileSize => 'Размер миниатюр';

  @override
  String get pageNumbers => 'Номера страниц';

  @override
  String get pageNumbersHint => 'номера: 1,5-8,10';

  @override
  String get pageNumbersTip =>
      'Выбрать страницы номерами, например 1,5-8,10, и нажать Enter. Выбранные страницы берут шаги (Найти текст, Распознать…), обмен с чатом, экспорт и «Перевести выбранные».';

  @override
  String pageNumbersWrong(String part, String count) {
    return 'Не понял «$part»: страниц всего $count';
  }

  @override
  String get pageNumbersPick => 'Выбрать (Enter)';

  @override
  String translateSelected(String count) {
    return 'Перевести выбранные ($count)';
  }

  @override
  String get translateShort => 'Перевести';

  @override
  String translateShortCount(String count) {
    return 'Перевести ($count)';
  }

  @override
  String get translateWhich =>
      'Что переводить: всё или только выбранные страницы (выбор запоминается)';

  @override
  String get translateAllPages => 'Перевести всё';

  @override
  String get translateSelectedHint =>
      'Выберите страницы: Ctrl+щелчок в списке, номера вроде 1,5-8 или галочки в сетке';

  @override
  String get exportNumbers => 'Выбранные / номера';

  @override
  String exportNumbersReady(String done, String count) {
    return 'Переведённых среди них: $done из $count — сохранятся только они';
  }

  @override
  String get exportNames => 'Имена файлов';

  @override
  String get exportNamesPages => 'Как у страниц';

  @override
  String get exportNamesTemplate => 'Имя + номер';

  @override
  String get exportNamePrefix => 'Имя (текст перед номером)';

  @override
  String get exportNameStart => 'Начать с';

  @override
  String get exportNameStartWrong => 'Только цифры';

  @override
  String exportNamesExample(String example) {
    return 'Получится: $example  (цифр в номере столько, сколько написано в «Начать с»)';
  }

  @override
  String get keyNavigator => 'Мини-вид: показать или скрыть';

  @override
  String navigatorToggle(String key) {
    return 'Мини-вид — вся страница с рамкой того, что видно; щелчок или перетаскивание в нём переносит вид ($key)';
  }

  @override
  String get settingsAsPanel =>
      'Настройки панелью рядом со страницей: страница остаётся видна';

  @override
  String get settingsFullWindow => 'Настройки на всё окно';

  @override
  String get settingsView => 'Открывать настройки';

  @override
  String get settingsViewFull => 'На всё окно';

  @override
  String get settingsViewPanel => 'Панелью рядом со страницей';

  @override
  String get settingsViewLast => 'Как в прошлый раз';

  @override
  String get settingsViewHelp =>
      'Пока программа открыта, настройки открываются так, как вы их оставили (кнопка в заголовке настроек). Здесь — как открывать после запуска программы.';

  @override
  String removePicked(String count) {
    return 'Убрать выбранные ($count)…';
  }

  @override
  String removePagesTitle(String count) {
    return 'Убрать из списка страниц: $count?';
  }

  @override
  String get removePagesBody =>
      'Файлы на диске останутся. Ctrl+Z сразу после этого вернёт страницы вместе с переводом и правками.';

  @override
  String get removePagesYes => 'Убрать';

  @override
  String pagesRemoved(String count) {
    return 'Убрано из списка: $count. Ctrl+Z — вернуть.';
  }

  @override
  String get exportRemember => 'Запоминать эти настройки';

  @override
  String get exportRememberHelp =>
      'Выключено — окно каждый раз открывается с обычными настройками.';

  @override
  String get exportRemovePages => 'Убрать выгруженные страницы из проекта';

  @override
  String get exportRemovePagesHelp =>
      'Файлы на диске останутся; Ctrl+Z сразу после этого вернёт страницы.';

  @override
  String exportSavedRemoved(String path, String count) {
    return 'Сохранено: $path. Убрано из проекта: $count (Ctrl+Z — вернуть).';
  }

  @override
  String get exportNothingWritten =>
      'Ничего не сохранено: у выбранных страниц нет нужных картинок (например, они ещё не очищены)';

  @override
  String exportSavedLeftOut(String path, String count) {
    return 'Сохранено: $path. Пропущено — нет нужной картинки: $count';
  }

  @override
  String exportSavedRemovedLeft(String path, String removed, String left) {
    return 'Сохранено: $path. Убрано из проекта: $removed (Ctrl+Z — вернуть). Остались в проекте — нет нужной картинки: $left';
  }

  @override
  String get findInside => 'Найти блоки внутри рамки (столбцы, абзацы)';

  @override
  String get findInsideWhich => 'Как искать блоки внутри рамки';

  @override
  String get findInsideAuto => 'Авто: столбцы и абзацы';

  @override
  String get findInsideColumns => 'Только столбцы';

  @override
  String get findInsideParagraphs => 'Только абзацы';

  @override
  String get findInsideHint =>
      'Рамку можно сначала растянуть: найдётся и текст, который в неё не попал. Если рамка была распознана, новые блоки распознаются сразу.';

  @override
  String get findInsideNone => 'Внутри один блок: делить нечего.';

  @override
  String findInsideDone(String count) {
    return 'Найдено блоков: $count. Отменить — Ctrl+Z.';
  }

  @override
  String get appIcon => 'Иконка программы';

  @override
  String get appIconGreen => 'Зелёная';

  @override
  String get appIconBlue => 'Кот на синем';

  @override
  String get appIconNavy => 'Кот на тёмном';

  @override
  String get appIconRemove => 'Убрать свою картинку';

  @override
  String get appIconRemoved => 'Своя картинка убрана.';

  @override
  String get appIconRemovedBack =>
      'Своя картинка убрана, снова стоит зелёная иконка.';

  @override
  String appIconRemoveFailed(String error) {
    return 'Не удалось убрать картинку: $error';
  }

  @override
  String get appIconCustom => 'Своя картинка…';

  @override
  String get appIconOther => 'Другая картинка…';

  @override
  String get appIconHelp =>
      'Окно и его кнопка на панели задач меняются сразу. Значок самого файла comic_translate.exe в папке программы всегда остаётся зелёным.';

  @override
  String appIconBadPicture(String error) {
    return 'Не удалось прочитать картинку: $error';
  }

  @override
  String get appIconNotLoaded =>
      'Windows не смогла загрузить эту иконку; у окна осталась прежняя.';

  @override
  String get updateShortcuts => 'Обновить ярлыки';

  @override
  String get updateShortcutsInfo =>
      'Ярлыки этой программы на рабочем столе, в «Пуске» и закреплённые на панели задач получат выбранную иконку. Windows может перерисовать их не сразу.';

  @override
  String shortcutsUpdated(int count) {
    return 'Обновлено ярлыков: $count';
  }

  @override
  String get shortcutsNoneTitle => 'Ярлыков не нашлось';

  @override
  String get shortcutsNoneBody =>
      'На рабочем столе, в «Пуске» и на панели задач нет ярлыков на эту копию программы. Создать ярлык на рабочем столе?';

  @override
  String get createDesktopShortcut => 'Создать на рабочем столе';

  @override
  String shortcutCreated(String path) {
    return 'Ярлык создан: $path';
  }

  @override
  String shortcutsFailed(String error) {
    return 'Не удалось изменить ярлыки: $error';
  }

  @override
  String get toolDraw =>
      'Рисование (D): поправить картинку после очистки — кисть, ластик, «Оригинал», заливка, пипетка';

  @override
  String get drawBrush =>
      'Кисть: закрашивает выбранным цветом. Shift + щелчок — прямая линия от прошлой точки';

  @override
  String get drawEraser =>
      'Ластик: стирает ваши мазки — снова видна очищенная страница';

  @override
  String get drawOriginal =>
      'Оригинал: возвращает исходный рисунок там, где проведёте (если очистка задела картинку)';

  @override
  String get drawFill =>
      'Заливка: щелчок закрашивает пузырь или пятно одного цвета выбранным цветом';

  @override
  String get drawPipette =>
      'Пипетка: щелчок берёт цвет со страницы. В остальных режимах — Alt + щелчок';

  @override
  String paintColour(String colour) {
    return 'Цвет кисти и заливки ($colour) — щелчок, чтобы выбрать';
  }

  @override
  String paintColourHover(String colour) {
    return 'Под мышью: $colour';
  }

  @override
  String get paintColourHoverNone =>
      'Здесь виден цвет под мышью, пока вы берёте цвет (пипетка или Alt)';

  @override
  String get paintColourCode => 'Код цвета';

  @override
  String get paintColourRecent => 'Недавние';

  @override
  String get fillTolerance =>
      'Допуск заливки: насколько отличающиеся оттенки она ещё захватывает';

  @override
  String get fillSpots => 'И пятна';

  @override
  String get fillSpotsHelp =>
      'Заливка закрывает и пятна внутри: остатки букв, грязь. Выключено — только цвет, по которому щёлкнули';

  @override
  String get clearPaints => 'Убрать все правки рисунка на этой странице';

  @override
  String previewToggle(String key) {
    return 'Как будет в итоге ($key): страница как при экспорте, без рамок и маски. Ещё раз — обратно. Держите O — исходная страница';
  }

  @override
  String previewOn(String key) {
    return 'Как будет в итоге. Обратно — $key или щелчок здесь';
  }

  @override
  String get keyDraw => 'Рисование';

  @override
  String get keyPreview => 'Как будет в итоге';

  @override
  String get drawArea =>
      'Выделение: обведите область (форма — справа). Пока она выделена, кисть, ластик, «Оригинал» и заливка работают только внутри; панель над страницей заливает её, возвращает в ней оригинал или стирает мазки. Esc — снять выделение';

  @override
  String get areaLasso => 'Лассо: обвести от руки, держа кнопку';

  @override
  String get areaPolygon =>
      'По точкам: щёлкайте углы; щелчок по первой точке, двойной щелчок или Enter — залить. Backspace убирает последнюю точку, Esc — всё';

  @override
  String get areaRectangle => 'Прямоугольник: протянуть от угла до угла';

  @override
  String get areaEllipse =>
      'Эллипс: протянуть наискосок (удобно для круглых пузырей)';

  @override
  String get toolPictures =>
      'Картинки (M): положить картинку (мем) на страницу или в пузырь; перетаскивать, тянуть за угол (с Shift — без сохранения пропорций), Delete — убрать';

  @override
  String get keyPictures => 'Картинки';

  @override
  String get pictureFiles => 'Картинки';

  @override
  String pictureUnreadable(String error) {
    return 'Не удалось прочитать картинку: $error';
  }

  @override
  String get pictureAdd => 'Добавить картинку…';

  @override
  String get pictureAddHelp =>
      'Картинка встанет в середину страницы. Выберите сначала пузырь — она встанет в него. Ctrl+V — вставить картинку, скопированную в браузере';

  @override
  String pictureAddIntoBubble(String number) {
    return 'Картинка встанет в пузырь $number';
  }

  @override
  String get pictureToShelf => 'Убрать выбранную картинку на полку';

  @override
  String get pictureRemove => 'Убрать выбранную картинку (Delete)';

  @override
  String get shelf => 'Полка';

  @override
  String shelfToggle(String count) {
    return 'Полка: пузыри и картинки, убранные с одной страницы, чтобы достать на другой ($count)';
  }

  @override
  String shelfPutBubbles(String count) {
    return 'Положить выбранные пузыри ($count)';
  }

  @override
  String get shelfPutHelp =>
      'Выбранные пузыри уходят со страницы вместе с текстом, переводом и оформлением. Ctrl+Z на странице вернёт их туда';

  @override
  String get shelfEmpty =>
      'Пусто. Пузырь кладётся кнопкой выше, картинка — в инструменте «Картинки»';

  @override
  String get shelfPicture => 'Картинка';

  @override
  String get shelfBubbleEmpty => 'Пузырь без текста';

  @override
  String get shelfTakeHelp => 'Щелчок — на эту страницу';

  @override
  String get shelfThrow => 'Выбросить';

  @override
  String get eraseShapeHelp =>
      'Кисть или контур: с контуром стирается или возвращается сразу всё внутри него';

  @override
  String get eraseShapeBrush => 'Кисть';

  @override
  String get pasteNoPicture =>
      'В буфере нет картинки. Скопируйте её (в браузере: правой кнопкой по картинке — «Копировать изображение») и снова нажмите Ctrl+V';

  @override
  String get keyPeekOriginal => 'Подглядеть оригинал (держать)';

  @override
  String pictureOpacity(String percent) {
    return 'Непрозрачность выбранной картинки: $percent %. Меньше — сквозь неё видно страницу';
  }

  @override
  String get picturesBack => 'Вернуть картинки, ушедшие за край страницы';

  @override
  String get pasteboardHelp =>
      'На столе рядом со страницей: перетащите на страницу (любую), чтобы положить её туда';

  @override
  String get selection => 'Выделение';

  @override
  String get selectionFill => 'Залить';

  @override
  String get selectionOriginal => 'Оригинал';

  @override
  String get selectionErase => 'Стереть мазки';

  @override
  String get selectionDrop => 'Снять (Esc)';

  @override
  String get settingsSearchHint => 'Найти настройку (Ctrl+F)';

  @override
  String get settingsSearchOpen => 'Найти настройку (Ctrl+F)';

  @override
  String get settingsSearchClear => 'Очистить (Esc)';

  @override
  String get settingsSearchNone =>
      'Ничего не нашлось. Попробуйте другое слово или только его начало.';

  @override
  String get settingsSearchSection => 'Раздел';

  @override
  String settingsSearchCount(int count) {
    return 'Найдено: $count';
  }

  @override
  String get settingsSets => 'Наборы и шаблоны настроек';

  @override
  String get presetWeak => 'Слабый компьютер';

  @override
  String get presetRecommended => 'Рекомендуемые';

  @override
  String get presetHigh => 'Высокое качество';

  @override
  String get presetsHelp =>
      'Готовые наборы меняют только то, что нагружает компьютер: как программа читает и очищает текст. Язык, переводчик, ключи и клавиши не трогают.';

  @override
  String presetTitle(String name) {
    return 'Набор «$name»';
  }

  @override
  String get presetNothing => 'Всё уже так — менять нечего.';

  @override
  String presetLocked(String sections) {
    return 'Не меняется — раздел под замком: $sections';
  }

  @override
  String get presetApply => 'Применить';

  @override
  String presetApplied(String name) {
    return 'Набор «$name» применён';
  }

  @override
  String presetSeconds(int seconds) {
    return '$seconds с';
  }

  @override
  String get templatesTitle => 'Мои шаблоны';

  @override
  String get templatesNone =>
      'Шаблонов пока нет. Сохраните свои настройки — и сможете вернуться к ним одной кнопкой или перенести на другой компьютер.';

  @override
  String get templateSave => 'Сохранить мои настройки как шаблон…';

  @override
  String get templateLoad => 'Загрузить шаблон из файла…';

  @override
  String get templateName => 'Название шаблона';

  @override
  String templateReplaceAsk(String name) {
    return 'Шаблон «$name» уже есть. Заменить его?';
  }

  @override
  String get templateReplace => 'Заменить';

  @override
  String templateSaved(String name) {
    return 'Шаблон «$name» сохранён';
  }

  @override
  String get templateApply => 'Применить';

  @override
  String get templateExport => 'Сохранить в файл…';

  @override
  String templateDeleteAsk(String name) {
    return 'Удалить шаблон «$name»?';
  }

  @override
  String templateApplyTitle(String name) {
    return 'Применить шаблон «$name»?';
  }

  @override
  String get templateApplyText =>
      'Настройки всех разделов станут как в шаблоне. Ключи API, свои серверы, папка моделей и видеокарта не меняются.';

  @override
  String templateApplyLocked(String sections) {
    return 'Под замком: $sections. Как применить шаблон?';
  }

  @override
  String get templateApplyUnlocked => 'Только незаблокированные';

  @override
  String get templateApplyAll => 'Полностью (и замки как в шаблоне)';

  @override
  String templateApplied(String name) {
    return 'Шаблон «$name» применён';
  }

  @override
  String get templateBadFile => 'Это не файл шаблона настроек.';

  @override
  String templateExported(String path) {
    return 'Шаблон сохранён: $path';
  }

  @override
  String get templatesPrivacy =>
      'Ключи API, свои серверы, недавние проекты и папка моделей в шаблон не попадают.';

  @override
  String get sectionLock =>
      'Поставить замок: наборы и шаблоны не будут менять этот раздел';

  @override
  String get sectionUnlock =>
      'Раздел под замком: наборы и шаблоны его не меняют. Нажмите, чтобы снять замок';

  @override
  String get sectionLocked => 'Под замком';

  @override
  String get usageKeyRemoved => 'удалённый ключ';

  @override
  String switchKeyContinue(String key) {
    return 'Перейти на «$key» и продолжить';
  }

  @override
  String get modelOpusBigEnRu =>
      'Офлайн-перевод английский → русский, большая модель (OPUS-MT tc-big)';

  @override
  String get modelOpusBigRuEn =>
      'Офлайн-перевод русский → английский, большая модель (OPUS-MT tc-big)';

  @override
  String get modelIndex2b => 'Офлайн-перевод «Среднее» (Index-Translate-2B)';

  @override
  String get modelIndex9b => 'Офлайн-перевод «Высокое» (Index-Translate-9B)';

  @override
  String get indexVisionOcr =>
      'Распознавать картинки через Index-Translate (эксперимент)';

  @override
  String get indexVisionOcrHelp =>
      'Английский, японский, корейский и китайский. На «Высоком» Index-Translate-9B перечитывает сомнительные блоки. На «Ультра» Index-Translate-35B читает каждый блок. Модели возвращают текст на языке оригинала. При необходимости программа предложит скачать визуальный энкодер.';

  @override
  String get indexVisionOcrUnavailable =>
      'Для Index-Translate на этом уровне нужно больше оперативной памяти или поддерживаемое устройство. Программа использует настройки PaddleOCR-VL для этого уровня.';

  @override
  String get modelIndexVision9b => 'Визуальный энкодер для Index-Translate-9B';

  @override
  String get modelIndexVision35b =>
      'Визуальный энкодер для Index-Translate-35B-A3B';

  @override
  String get modelIndexVisionInfo =>
      'Файл mmproj для локального распознавания картинок. Нужна также соответствующая модель Index-Translate.';

  @override
  String get modelIndex35b =>
      'Офлайн-перевод «Ультра» (Index-Translate-35B-A3B, около 23 ГБ памяти)';

  @override
  String get modelIndexInfo =>
      'Нейросеть-переводчик bilibili Index-Translate для llama.cpp: переводит на компьютере, без интернета, 150 языков, слушается глоссария и подсказок. Живую речь переводит естественнее OPUS-MT. Лицензия Apache-2.0.';

  @override
  String get modelOpusBigInfo =>
      'Уровень «Высокое» офлайн-переводчика: заметно точнее обычной модели, примерно в 1,7 раза медленнее (около 0,7 с на пузырь на слабом ноутбуке). Переведена в ONNX этим проектом из моделей Helsinki-NLP; лицензия CC-BY 4.0.';

  @override
  String get dictTitle => 'Словарь (англ. → рус.)';

  @override
  String get dictMenu => 'Словарь (англ. → рус.)…';

  @override
  String get dictLookUp =>
      'Найти в словаре: сначала выделите слово или выражение в оригинале';

  @override
  String get dictContextMenu => 'В словаре';

  @override
  String get dictSearchHint => 'Английское слово или выражение';

  @override
  String get dictEmpty =>
      'Введите английское слово или выражение, например gave up. В панели «Текст» можно выделить слово в оригинале и нажать кнопку с книгой.';

  @override
  String dictNotFound(String query) {
    return '«$query» нет в словаре.';
  }

  @override
  String get dictSimilar => 'Слова, которые начинаются так же:';

  @override
  String get dictTranslateOffline => 'Перевести офлайн';

  @override
  String get dictNoOfflineModel =>
      'Офлайн-переводчик не скачан (Настройки → Модели).';

  @override
  String dictNotDownloaded(String size) {
    return 'Словарь ещё не скачан. Он работает без интернета и занимает $size. Источник — Викисловарь (CC-BY-SA 4.0).';
  }

  @override
  String get dictDownload => 'Скачать словарь';

  @override
  String dictBroken(String error) {
    return 'Файл словаря не читается: $error. Удалите его в «Настройки → Модели» и скачайте заново.';
  }

  @override
  String get dictAddHint =>
      'Нажмите на русское слово — оно попадёт в словарь имён и терминов проекта.';

  @override
  String get dictAddTip => 'Добавить в словарь имён и терминов';

  @override
  String dictAdded(String term, String word) {
    return 'Добавлено в словарь терминов: $term → $word';
  }

  @override
  String dictAlreadyThere(String term) {
    return '«$term» уже есть в словаре терминов';
  }

  @override
  String dictEnglish(int count) {
    return 'По-английски ($count)';
  }

  @override
  String get dictOnlyEnglish =>
      'Есть только английские толкования (выключены в «Настройки → Переводчик»).';

  @override
  String dictPos(String pos) {
    String _temp0 = intl.Intl.selectLogic(pos, {
      'noun': 'существительное',
      'verb': 'глагол',
      'adj': 'прилагательное',
      'adv': 'наречие',
      'intj': 'междометие',
      'phrase': 'выражение',
      'name': 'имя',
      'prep': 'предлог',
      'pron': 'местоимение',
      'conj': 'союз',
      'num': 'числительное',
      'det': 'определитель',
      'particle': 'частица',
      'contraction': 'сокращение',
      'abbrev': 'сокращение',
      'prefix': 'приставка',
      'suffix': 'суффикс',
      'prep_phrase': 'выражение',
      'proverb': 'пословица',
      'other': '?',
    });
    return '$_temp0';
  }

  @override
  String get dictShowEnglish => 'Показывать английские толкования в словаре';

  @override
  String get dictShowEnglishHelp =>
      'Свёрнуты; раскрываются сами, если у слова нет русского перевода.';

  @override
  String get dictInfo =>
      'Офлайн-словарь английский → русский из Викисловаря: русские слова по значениям, толкования и примеры для 92 тыс. слов и выражений, а ещё английские толкования для 345 тыс. — в том числе разговорных слов и выражений. Открывается кнопкой с книгой у пузыря в панели «Текст» (сначала выделите слово в оригинале) или из меню «Чат». Нажатое русское слово попадает в словарь имён и терминов проекта. Скачивается в «Настройки → Модели».';

  @override
  String get modelDictEnRu => 'Словарь английский → русский (Викисловарь)';

  @override
  String get modelDictEnRuInfo =>
      'Офлайн-словарь: русские слова, толкования и примеры для 92 тыс. английских слов и выражений и английские толкования ещё для 345 тыс., в том числе разговорных. Собран этим проектом из Викисловаря (выгрузка kaikki.org / wiktextract); лицензия CC-BY-SA 4.0.';

  @override
  String get glossarySearch => 'Поиск';

  @override
  String get glossaryAsList => 'Списком';

  @override
  String get glossaryAsText => 'Текстом';

  @override
  String get glossaryDeleteLine => 'Удалить строку';

  @override
  String get glossaryNothing => 'Ничего не найдено';

  @override
  String get glossaryEmptyList =>
      'Пусто. Добавьте строки во вкладке «Текстом» или из словаря.';

  @override
  String get screenTool => 'Экранный переводчик';

  @override
  String get screenToolHelp =>
      'Переводит игры, сайты и программы прямо поверх экрана: шарик у края экрана, области — перевести один раз или следить.';

  @override
  String get screenOnce => 'Один раз';

  @override
  String get screenOnceHelp =>
      'Обведите текст рамкой — перевод появится поверх него (Alt+Q). Esc — отмена.';

  @override
  String get screenWatch => 'Следить';

  @override
  String get screenWatchHelp =>
      'Обведите рамкой — перевод обновляется, когда текст в ней меняется (Alt+W).';

  @override
  String get screenWhole => 'Весь экран';

  @override
  String get screenWholeHelp => 'Перевести всё на этом мониторе один раз.';

  @override
  String get screenAgain => 'Ещё раз';

  @override
  String get screenAgainHelp =>
      'Все рамки читаются заново сейчас (и следящие); убранные разовые возвращаются на место (Alt+R).';

  @override
  String get screenOriginal => 'Оригинал';

  @override
  String get screenOriginalHelp =>
      'Спрятать переводы и посмотреть оригинал; нажмите ещё раз — переводы вернутся.';

  @override
  String get screenPause => 'Пауза';

  @override
  String get screenResume => 'Продолжить';

  @override
  String get screenClear => 'Убрать всё';

  @override
  String get screenClearHelp => 'Убрать все рамки и переводы (Alt+X).';

  @override
  String get screenBack => 'Выключить';

  @override
  String get screenCollapse => 'Свернуть в шарик';

  @override
  String get screenLookPlate => 'Быстрая плашка 1';

  @override
  String get screenLookInPlace => 'На месте';

  @override
  String get screenLookHelp =>
      'Плашка ваших цветов поверх оригинала (тёмная, светлая или свои цвета) или плашка цвета фона «на месте». Переводы на экране меняются сразу.';

  @override
  String get screenChooseHint =>
      'Обведите текст мышью. Esc или правая кнопка — отмена.';

  @override
  String get screenNoAreas =>
      'Рамок пока нет. Нажмите «Один раз» или «Следить».';

  @override
  String get screenReading => 'Распознаю…';

  @override
  String get screenNothing => 'Текст не найден';

  @override
  String screenFailed(String error) {
    return 'Ошибка: $error';
  }

  @override
  String screenTranslator(String name) {
    return 'Переводчик: $name';
  }

  @override
  String get screenWatching => 'Следит';

  @override
  String get screenRemoveArea => 'Убрать эту рамку';

  @override
  String get screenOnlyWindows =>
      'Экранный переводчик пока работает только на Windows и Android.';

  @override
  String screenStartFailed(String error) {
    return 'Экранный переводчик не запустился: $error';
  }

  @override
  String get settingsScreen => 'Экранный переводчик';

  @override
  String get screenSettingsIntro =>
      'Переводит игры, сайты и программы поверх экрана: шарик у края экрана, рамки «Один раз» и «Следить». Текст здесь ищется и распознаётся как для «Сайтов и игр».';

  @override
  String get screenStart => 'Запустить экранный переводчик';

  @override
  String get screenTranslatorLabel => 'Переводчик экрана';

  @override
  String screenTranslatorSame(String name) {
    return 'Как в программе ($name)';
  }

  @override
  String get screenTranslatorHelp =>
      'Офлайн на экране всегда работает на уровне «Низкое», в быстром режиме: перевод появляется быстрее и не нужно качать большие модели.';

  @override
  String get screenLook => 'Вид перевода';

  @override
  String get screenWatchEvery => 'Следящая рамка смотрит на экран';

  @override
  String get screenEvery300 => '3 раза в секунду';

  @override
  String get screenEvery500 => '2 раза в секунду';

  @override
  String get screenEvery1000 => 'раз в секунду';

  @override
  String get screenEvery2000 => 'раз в 2 секунды';

  @override
  String get screenWatchHelp2 =>
      'Чаще — перевод успевает быстрее, но процессор работает больше. Для игр подходит 0,5 с, для видео с субтитрами — 0,3 с.';

  @override
  String get screenHotKeys => 'Горячие клавиши';

  @override
  String get screenHotKeysHelp =>
      'Клавиши работают в любой программе, пока включён экранный переводчик; каждую можно поменять ниже.';

  @override
  String get screenShowInShots => 'Перевод виден на снимках и записи экрана';

  @override
  String get screenShowInShotsHelp =>
      'Включите, если записываете видео или делаете снимки экрана с переводом. Тогда перевод на долю секунды прячется, когда программа смотрит на экран.';

  @override
  String get screenBallRight => 'Шарик у правого края (выкл. — у левого)';

  @override
  String get screenSettings => 'Настройки';

  @override
  String get screenOffline => 'Офлайн (быстро)';

  @override
  String get screenNeedsApproval =>
      'Этот переводчик отправляет текст в интернет, а разрешения «всегда» для него нет. Запустите экранный переводчик заново из программы — она спросит.';

  @override
  String get screenMulti => 'Несколько рамок';

  @override
  String get screenMultiHelp =>
      'Обведите сразу несколько мест, потом «Перевести» (Enter); «Запомнить» сохранит их как набор — потом переводить одной кнопкой (Alt+E).';

  @override
  String get screenMultiHint =>
      'Обведите все нужные места. Enter — перевести, Esc — отмена.';

  @override
  String screenFramesCount(int n) {
    return 'Рамок: $n';
  }

  @override
  String get screenTranslateNow => 'Перевести';

  @override
  String get screenRemember => 'Запомнить';

  @override
  String get screenWholeFrame => 'Рамка целиком';

  @override
  String get screenWholeFrameHelp =>
      'Всё внутри рамки — один текст с одним переводом на всю рамку (выкл.: каждый найденный кусок текста переводится отдельно). С «С картинки» снимок рамки уходит модели целиком, без поиска текста.';

  @override
  String get screenRememberFrames => 'Запомнить рамки';

  @override
  String get screenRememberFramesHelp =>
      'Сохранить рамки на экране как набор: потом они переводятся одной кнопкой, там же.';

  @override
  String get screenSets => 'Наборы рамок';

  @override
  String screenSetName(int n) {
    return 'Набор $n';
  }

  @override
  String get screenSetTranslate => 'Перевести этот набор сейчас';

  @override
  String get screenSetShow => 'Показать рамки набора контуром';

  @override
  String get screenSetDelete => 'Удалить набор';

  @override
  String get settingsSideComics => 'Комиксы';

  @override
  String get settingsSideScreen => 'Экран';

  @override
  String get screenPartMain => 'Основное';

  @override
  String get screenPartRead => 'Распознавание';

  @override
  String get screenPartKeys => 'Клавиши и шарик';

  @override
  String screenSendsTo(String host) {
    return 'Отправляет текст на $host';
  }

  @override
  String get screenReadIntro =>
      'Как экран находит и распознаёт текст. Движок, модель и способ перевода здесь свои — отдельно от «Комиксов»; подключения «Своего сервера» и ключи общие.';

  @override
  String get screenModelReadingHint =>
      'Читает нейросеть по ключу: с «Распознавать и переводить одним запросом» (и «Только перевод») в её настройках она и переводит на экране — одним запросом на рамку.';

  @override
  String get screenBallColours => 'Кольцо шарика';

  @override
  String get screenBallIdle => 'серое — ничего не идёт';

  @override
  String get screenBallBusy => 'синее — распознаёт или переводит';

  @override
  String get screenBallWatching => 'зелёное — следит за рамками';

  @override
  String get screenBallError =>
      'красное — что-то не получилось (подробности на панели)';

  @override
  String get screenSetsIntro =>
      'Рамки, запомненные на панели («Запомнить рамки» или «Запомнить» при выделении нескольких): переводятся заново одной кнопкой, контур показывает, где они.';

  @override
  String get screenSetsNone => 'Наборов пока нет.';

  @override
  String screenSetFrames(int n, int w) {
    return 'Рамок: $n, следящих: $w';
  }

  @override
  String get screenBarMove => 'Переставить эту полоску к другому краю экрана';

  @override
  String get screenSizeEach => 'Размер шрифта под каждый кусок отдельно';

  @override
  String get screenSizeEachHelp =>
      'Каждый найденный кусок текста получает самый крупный размер, который влезает в его место, — как у других экранных переводчиков. Выключено: у кусков одного абзаца общий размер, и фраза, найденная по частям, не прыгает по размеру.';

  @override
  String screenReadingFor(int s) {
    return 'Распознаю и перевожу… $s с';
  }

  @override
  String screenReadingLong(int s) {
    return 'Всё ещё жду, $s с: обычно это медленно отвечает сервер переводчика. Сам остановится по истечении своего времени ожидания (Настройки → Переводчик); × убирает рамку.';
  }

  @override
  String get screenHistory => 'История';

  @override
  String get screenHistoryKeep => 'Вести историю';

  @override
  String get screenHistoryKeepHelp =>
      'Что экранный переводчик распознал и перевёл — хранится только на этом компьютере (последние 2000).';

  @override
  String get screenHistorySearch => 'Поиск по истории';

  @override
  String get screenHistoryEmpty => 'Пока пусто.';

  @override
  String get screenHistoryClear => 'Очистить историю';

  @override
  String get screenHistoryClearAsk =>
      'Удалить всю историю экранного переводчика? Отменить будет нельзя.';

  @override
  String get screenHistoryCopy => 'Скопировать оригинал и перевод';

  @override
  String get screenHistoryCopied => 'Скопировано';

  @override
  String get cleanupTitle => 'Очистка данных';

  @override
  String get cleanupOpen => 'Очистить данные…';

  @override
  String get cleanupIntro =>
      'Выберите, что удалить. Сначала ничего не выбрано; перед удалением программа спросит ещё раз.';

  @override
  String get cleanupLogs => 'Журналы';

  @override
  String get cleanupRuns => 'Папки тестового режима';

  @override
  String get cleanupReports => 'Отчёты об ошибках';

  @override
  String get cleanupCache => 'Кэш';

  @override
  String get cleanupScreenHistory => 'История экранного переводчика';

  @override
  String get cleanupTranslatorHistory => 'История запросов к переводчикам';

  @override
  String get cleanupUsage => 'Подсчёт расходов на платные сервисы';

  @override
  String get cleanupTemplates => 'Мои шаблоны настроек';

  @override
  String get cleanupFonts => 'Мои шрифты';

  @override
  String get cleanupIcon => 'Мой значок программы';

  @override
  String cleanupKeys(int n) {
    return 'Ключи API ($n)';
  }

  @override
  String get cleanupKeysHelp =>
      'Из защищённого хранилища Windows: их придётся вводить заново.';

  @override
  String get cleanupAll => 'Выбрать всё (как при удалении программы)';

  @override
  String cleanupNext(String size) {
    return 'Удалить… ($size)';
  }

  @override
  String get cleanupNothing => 'Программа ничего не хранит — чистить нечего.';

  @override
  String get cleanupSureTitle => 'Удалить насовсем?';

  @override
  String cleanupSure(int n, String size) {
    return 'Частей: $n, всего $size. Отменить будет нельзя:';
  }

  @override
  String get cleanupDelete => 'Удалить';

  @override
  String cleanupDone(String size) {
    return 'Удалено: $size. Файлы, занятые прямо сейчас (сегодняшний журнал), остались.';
  }

  @override
  String get screenProgramOpen => 'Открыть программу';

  @override
  String get screenProgramOpenHelp =>
      'Откроется окно программы, а экранный переводчик продолжит работать (шарик и переводы останутся на экране).';

  @override
  String get screenProgramHide =>
      'Скрыть окно программы (экранный переводчик останется)';

  @override
  String get screenProgramHideShort => 'Скрыть программу';

  @override
  String get screenArea => 'Область';

  @override
  String get screenProgram => 'Программа';

  @override
  String get screenTurnOff => 'Выключить экранный переводчик';

  @override
  String get screenTurnOffHelp =>
      'Шарик и переводы уберутся; окно программы останется как есть.';

  @override
  String get screenBallTips =>
      'Щелчок по шарику — это меню; двойной щелчок — весь экран; удерживать — оригинал, пока держите; тянуть — переставить.';

  @override
  String get screenTranslatorSwitch =>
      'Нажмите, чтобы сменить переводчик экрана.';

  @override
  String get screenLookSwitch =>
      'Нажмите, чтобы сменить: тёмная плашка или плашка цвета фона.';

  @override
  String get screenReport => 'Сообщить о проблеме (собрать отчёт)';

  @override
  String get screenPlateRow => 'Плашка';

  @override
  String get screenLookLight => 'Быстрая плашка 2';

  @override
  String get screenLookHelpInPlace => 'На месте — плашка цвета фона';

  @override
  String get screenLookMine => 'Мои цвета';

  @override
  String screenTextSizeRow(String size) {
    return 'Текст: $size';
  }

  @override
  String get screenTextSmaller =>
      'Текст мельче (или колёсико над окном перевода)';

  @override
  String get screenTextLarger => 'Текст крупнее';

  @override
  String get screenOneRequest => 'Объединить рамки';

  @override
  String get screenOneRequestHelp =>
      'Несколько рамок, выделенных разом (или набор), уходят одним запросом: меньше запросов, и переводчик видит весь текст вместе. Выкл. — каждая рамка отдельным запросом. Какую часть каждой рамки читать, задаёт «Рамка целиком».';

  @override
  String get screenDisplayOver => 'Поверх текста';

  @override
  String get screenDisplayWindow => 'В окне';

  @override
  String get screenDisplayHelp =>
      'Поверх текста — перевод закрывает оригинал. В окне — текст читается в своей рамке, а перевод показывается в отдельном окне: его можно перетащить куда угодно и растянуть за уголок, колёсико меняет размер текста. Саму рамку двигает ✥ на её кнопках.';

  @override
  String screenEmptyFrame(int n, String reason) {
    return 'рамка $n: $reason';
  }

  @override
  String get screenEmptyBlank =>
      'Картинка в рамке одного цвета. Если текст там есть — программа не даёт снимать своё окно (защищённое видео, игра в эксклюзивном полноэкранном режиме): попробуйте оконный режим или «окно без рамки».';

  @override
  String get screenEmptyNoText =>
      'Детектор не нашёл текст в рамке. Комиксы или манга — выберите «Комиксы и манга» в «Экран → Основное»; или переводите «С картинки» с «Рамкой целиком».';

  @override
  String get screenEmptyUnreadable =>
      'Текст найден, но не распознан. Попробуйте рамку побольше или другой уровень распознавания.';

  @override
  String get screenEmptyUntranslated =>
      'Текст распознан, но перевода нет: переводчик (или модель) ничего не вернул. Что ушло и что ответил сервер — «История запросов».';

  @override
  String get screenEmptySameText =>
      'Перевод вернулся таким же, как текст: имя, число — или неверно указан язык текста (Настройки → Экран → Язык текста).';

  @override
  String get screenViewSimple => 'Простой';

  @override
  String get screenViewFull => 'Расширенный';

  @override
  String get screenGroupTranslation => 'Перевод';

  @override
  String get screenSourceLabel => 'Язык текста на экране';

  @override
  String screenSourceSame(String name) {
    return 'Как в программе ($name)';
  }

  @override
  String get screenContentLabel => 'Что на экране';

  @override
  String get screenContentScreens => 'Сайты, игры, программы (строки текста)';

  @override
  String get screenContentComics =>
      'Комиксы и манга (пузыри, вертикальный текст)';

  @override
  String get screenContentHelp =>
      'Как искать текст в рамке. Строки подходят для сайтов и игр; для комиксов и манги лучше поиск пузырей, как в редакторе (вертикальный японский текст не режется поперёк). Нейросеть по ключу при «Рамке целиком» читает рамку сама, без поиска текста.';

  @override
  String get screenPreviewOriginal =>
      'Where did you hide the key? I will wait at the gate.';

  @override
  String get screenPreviewTranslation => 'КУДА ТЫ СПРЯТАЛ КЛЮЧ? ЖДУ У ВОРОТ.';

  @override
  String get screenPlateColour => 'Цвет плашки';

  @override
  String get screenTextColour => 'Цвет текста';

  @override
  String screenOpacity(String percent) {
    return 'Плотность плашки: $percent %';
  }

  @override
  String get screenTextCase => 'Регистр букв';

  @override
  String get screenTextSize => 'Размер текста';

  @override
  String get screenSizeAuto => 'Сам';

  @override
  String get screenSizeOwn => 'Свой';

  @override
  String screenSizeOwnValue(int n) {
    return 'Размер: $n';
  }

  @override
  String screenSizeScale(String percent) {
    return 'Примерно как у оригинала × $percent %';
  }

  @override
  String get screenSizeHelp =>
      '«Сам» подбирает размер по оригиналу, «Свой» задаёт желаемый размер. В обоих режимах текст переносится и уменьшается, чтобы поместиться. Размер также меняется кнопками A− и A+ в меню шарика.';

  @override
  String screenMinFont(int n) {
    return 'Желаемый минимум: $n';
  }

  @override
  String get screenAlignLeft => 'Строки от левого края (выкл. — по центру)';

  @override
  String get screenDisplay => 'Где показывать перевод';

  @override
  String get screenWindowOriginal => 'В окне показывать и распознанный текст';

  @override
  String get screenTapToClose => 'Щелчок по переводу убирает его';

  @override
  String get screenTapToCloseHelp =>
      'Разовый перевод уходит, следящий прячется до смены текста. Выкл. — щелчки проходят сквозь перевод в программу под ним.';

  @override
  String get screenEscToClose => 'Esc убирает разовые переводы';

  @override
  String get screenEscToCloseHelp =>
      'Только пока они есть на экране; следящие рамки остаются, а в остальное время Esc принадлежит игре.';

  @override
  String get screenHighlight => 'Подсвечивать область, которая читается';

  @override
  String get screenHighlightHelp =>
      'Жёлтая рамка показывает, что уходит на распознавание, — а с переводчиком или нейросетью через интернет и что отправляется (весь экран тоже).';

  @override
  String get screenFrameButtons =>
      'Кнопки над каждой рамкой (✥ / ⤢ / глаз / ⟳ / ×)';

  @override
  String get screenFrameButtonsHelp =>
      'Полоска над рамкой: ✥ — передвинуть рамку, ⤢ — изменить её (подвинуть, растянуть за уголок; затем прочитать заново), глаз — спрятать или показать перевод (удерживать — оригинал), ⟳ — прочитать заново, × — убрать. Выкл. — полоски нет, остаётся только плашка перевода. Подсветка читаемой области — отдельный переключатель ниже.';

  @override
  String get screenGroupFrames => 'Рамки и слежка';

  @override
  String get screenWatchMode => 'Следящие рамки читаются заново';

  @override
  String get screenWatchAuto => 'сами';

  @override
  String get screenWatchManual => 'по кнопке';

  @override
  String get screenWatchHow =>
      'Сами — следящая рамка через заданный промежуток смотрит на экран и сравнивает картинку с той, что читала в прошлый раз; если картинка изменилась и на следующем взгляде уже не меняется (текст допечатался), рамка читается и переводится заново. Если прочиталось почти то же самое (отличие в букву), перевод остаётся. По кнопке — рамка читается только по «Ещё раз» в меню шарика, его клавише или ⟳ на рамке: для медленных или платных переводчиков.';

  @override
  String get screenWatchSeconds => 'Смотреть на экран каждые (секунд, 0,2–60)';

  @override
  String get screenBallEmpty =>
      'оранжевое — над рамкой нечего показать (почему — написано на рамке и в меню)';

  @override
  String get screenKeyRefused => 'Занята другой программой — выберите другую';

  @override
  String get screenKeyCaptureBody =>
      'Нажмите сочетание. Оно работает в любой программе, пока включён экранный переводчик, поэтому берите Ctrl или Alt с буквой либо F1–F24.';

  @override
  String get screenKeyNeedsModifier =>
      'Добавьте Ctrl или Alt (или выберите F1–F24, Pause, Scroll Lock, Insert): одиночная клавиша перестала бы работать во всех программах.';

  @override
  String get screenKeyReserved =>
      'Esc убирает переводы; выберите другую клавишу.';

  @override
  String get screenKeyUnknown => 'Эту клавишу нельзя сделать глобальной.';

  @override
  String get screenLastEmpty => 'Последний кадр без перевода';

  @override
  String get screenLastEmptyHelp =>
      'Что видел экранный переводчик, когда показать было нечего (logs/screen_last_empty.png): откройте его в редакторе и посмотрите, что там находится и распознаётся.';

  @override
  String get screenViewHelp =>
      'Простой режим скрывает кнопки над рамками и подсветку. Расширенный показывает их.';

  @override
  String get screenViewSimpleTip => 'Скрыть кнопки над рамками и подсветку';

  @override
  String get screenViewFullTip => 'Показать кнопки над рамками и подсветку';

  @override
  String get screenViewCustom => 'Кнопки и подсветка настроены отдельно.';

  @override
  String get screenChooseColour => 'Палитра';

  @override
  String get screenColourHue => 'Оттенок';

  @override
  String get screenColourInvalid =>
      'Введите шесть цифр или букв HEX, например #202020.';

  @override
  String get screenWindowOriginalHelp =>
      'Для «В окне»: под переводом виден и распознанный текст.';

  @override
  String get screenDisplayOverHelp =>
      'Перевод закрывает оригинал прямо на месте.';

  @override
  String get screenDisplayWindowHelp =>
      'Выделяете текст в одном месте — перевод в отдельном окне в другом. Окно двигается, растягивается и запоминает место; исходную рамку двигает ✥.';

  @override
  String get screenDisplayOverSteps =>
      'Поверх текста: плашка перевода ложится на оригинал. Чтобы осталась только плашка — выключите «Кнопки над каждой рамкой» и «Подсвечивать область, которая читается».';

  @override
  String get screenDisplayWindowSteps =>
      'В окне: 1) выделите область («Один раз» или «Следить») — её текст читается там, где она есть; 2) перевод появится в своём окне — перетащите его за верхнюю полосу и растяните за уголок, место запомнится для следующих окон; 3) исходную рамку двигает ✥ на её кнопках, «Следить» читает именно её; колёсико над окном меняет размер текста.';

  @override
  String get screenFrameButtonsWindowHint =>
      'В окне исходную рамку двигает ✥: без кнопок её не переместить — только выделить заново.';

  @override
  String get screenDetails => 'Подробнее';

  @override
  String get screenDetailsHelp =>
      'Открыть «Экран → История»: последний кадр без перевода. Что ушло на сервер и что он ответил — «История запросов» в «Экран → Распознавание».';

  @override
  String get screenSettingsNew =>
      'новые настройки — со следующего чтения («Ещё раз» — сейчас)';

  @override
  String get screenDiagnostics => 'Если перевода нет';

  @override
  String get screenDiagnosticsHelp =>
      'Короткая причина видна в меню шарика и над рамкой. Подробности — в истории запросов (что ушло модели или переводчику и что вернулось) и в последнем кадре без перевода («Экран → История»).';

  @override
  String get screenEmptyModelNoText =>
      'Модель получила рамку целиком, но не нашла в ней текст (пустой ответ). Проверьте, что в рамке есть текст и выбранная модель видит картинки («Экран → Распознавание»).';

  @override
  String get screenEmptyModelNoTranslation =>
      'Модель не вернула перевод. С «Только перевод, без оригинала» распознанный текст отдельно не запрашивался, поэтому не видно, прочитала ли она что-то: выключите этот переключатель в «Экран → Распознавание», чтобы увидеть и оригинал.';

  @override
  String get screenEmptyShortBlank => 'кадр одного цвета (снимок пустой)';

  @override
  String get screenEmptyShortNoText => 'детектор не нашёл текст';

  @override
  String get screenEmptyShortUnreadable => 'текст найден, но не распознан';

  @override
  String get screenEmptyShortModelNoText => 'модель не нашла текст в рамке';

  @override
  String get screenEmptyShortModelNoTranslation =>
      'модель не вернула перевод (оригинал не запрашивался)';

  @override
  String get screenEmptyShortUntranslated => 'текст распознан, перевода нет';

  @override
  String get screenEmptyShortSameText => 'перевод совпал с оригиналом';

  @override
  String get screenModeImage => 'С картинки · 1 запрос';

  @override
  String get screenModeOcr => 'OCR + перевод';

  @override
  String get screenModeLabel => 'Способ перевода';

  @override
  String get screenModeImageHelp =>
      'Снимок рамки уходит модели, которая видит картинки, с просьбой сразу перевести: она читает и переводит одним сетевым запросом. Отдельного OCR и переводчика нет. Какую часть кадра отправлять, задаёт «Рамка целиком».';

  @override
  String get screenModeOcrHelp =>
      'Сначала OCR читает текст в рамке, затем выбранный переводчик экрана переводит прочитанное — два шага.';

  @override
  String get screenModeNeedsModel =>
      'Для «С картинки» нужна модель, которая видит картинки: в «Экран → Распознавание» выберите движок «Нейросеть по ключу: OpenRouter» или «Нейросеть по ключу: свой сервер» и модель. Нажмите, чтобы открыть.';

  @override
  String screenModeLocalHint(String name) {
    return 'Сейчас текст читает $name на этом компьютере, поэтому работает «OCR + перевод». Чтобы переводить с картинки одним запросом, выберите выше в «Движок распознавания экрана» «Нейросеть по ключу: OpenRouter» или «Нейросеть по ключу: свой сервер» и укажите модель, которая видит картинки.';
  }

  @override
  String screenMergeLimit(int n) {
    return 'Модель берёт до $n картинок за запрос («Картинок в одном запросе»); больше — следующим запросом.';
  }

  @override
  String get screenOnlyTranslation => 'Только перевод, без оригинала';

  @override
  String get screenOnlyTranslationHelp =>
      'Модель пишет только перевод — ответ короче и дешевле. Распознанный текст тогда не приходит: окно не покажет оригинал, в истории его не будет, а при пустом ответе не видно, прочитала ли она что-то.';

  @override
  String get screenOnlyTranslationOff => 'Работает вместе с «С картинки».';

  @override
  String get screenTranslatorByModel =>
      'Сейчас «С картинки»: переводит модель распознавания («Экран → Распознавание»), этот переводчик не вызывается. Он работает в режиме «OCR + перевод».';

  @override
  String screenOcrLine(String name) {
    return 'OCR: $name';
  }

  @override
  String screenOcrLineImage(String name) {
    return 'С картинки: $name';
  }

  @override
  String screenOcrHelp(String what) {
    return 'Распознаёт: $what. Затем переводит переводчик экрана.';
  }

  @override
  String screenOcrHelpImage(String what) {
    return '$what: читает снимок рамки и сразу переводит — одним запросом, без отдельного OCR и переводчика.';
  }

  @override
  String screenOcrConnection(String name) {
    return 'подключение «$name»';
  }

  @override
  String screenOcrModel(String name) {
    return 'модель $name';
  }

  @override
  String get screenOcrOpen => 'Нажмите — откроется «Экран → Распознавание».';

  @override
  String get screenOcrOwnServer => 'Свой сервер';

  @override
  String get screenOcrConnectionMissing => 'подключение удалено';

  @override
  String get screenOcrNoModel => 'модель не выбрана';

  @override
  String get screenOcrUnknown => 'движок недоступен';

  @override
  String screenOcrProblem(String problem) {
    return 'Распознавание: $problem — нажмите строку OCR.';
  }

  @override
  String get screenOcrGroup => 'Распознавание и способ перевода';

  @override
  String get screenOcrEngine => 'Движок распознавания экрана';

  @override
  String get screenOcrConnectionLabel => 'Подключение «Своего сервера»';

  @override
  String get screenOcrConnectionHelp =>
      'Адрес, ключ и шаблон запросов — общие с этим подключением «Своего сервера»; модель экрана своя, ниже.';

  @override
  String get screenOcrConnectionGone => 'Удалённое подключение';

  @override
  String get screenOcrOwnAddress => 'Свой адрес (из прежних настроек)';

  @override
  String get screenOcrMissingTitle =>
      'Подключение, через которое экран распознавал, удалено';

  @override
  String get screenOcrMissingHelp =>
      'Пока не выбрано другое, снимки экрана никуда не отправляются. Выберите подключение ниже, возьмите первое или распознавайте на этом компьютере.';

  @override
  String screenOcrUseFirst(String name) {
    return 'Взять «$name»';
  }

  @override
  String get screenOcrUseLocal => 'Распознавать на компьютере';

  @override
  String screenSourceLink(String name) {
    return 'Язык текста: $name';
  }

  @override
  String get screenSourceLinkHelp =>
      'Одна настройка экрана для распознавания и перевода; меняется в «Экран → Основное».';

  @override
  String get screenSourceChange => 'Изменить';

  @override
  String get screenFindGroup => 'Поиск текста на экране';

  @override
  String get screenFindNotUsed =>
      'Сейчас «С картинки» с «Рамкой целиком»: кадр уходит модели целиком, поиск текста не нужен (эти настройки — для «OCR + перевод» и рамок не целиком).';

  @override
  String get screenProfileEditor => 'Как в редакторе';

  @override
  String get screenProfileOwn => 'Свои настройки для экрана';

  @override
  String get screenProfileEditorHelp =>
      'Экран читает и переводит с настройками редактора, какие они сейчас: поиск текста, OCR и его модель, уровень, подготовка мелкого текста, проверка строк, порядок, язык и переводчик с уровнем. Изменения в редакторе действуют со следующего чтения.';

  @override
  String get screenProfileOwnHelp =>
      'У экрана свои поиск текста, OCR и модель, уровень, подготовка, язык и переводчик с уровнем: настройки редактора их не меняют, а их изменение здесь не меняет редактор.';

  @override
  String get screenProfileEditorDiffs =>
      'Отличия от редактора: рамка — отдельная картинка (обрезка, без проекта, глоссария и прошлых страниц главы), снимок никогда не уходит текстовому переводчику, модель распознавания получает только рамку, а маска, очистка и отрисовка редактора не запускаются — перевод рисуется поверх экрана.';

  @override
  String get screenProfileCopyToOwn => 'Скопировать в свои настройки';

  @override
  String get screenProfileCopyEditor => 'Скопировать настройки редактора';

  @override
  String get screenProfileBack => 'Вернуться к «Как в редакторе»';

  @override
  String get screenProfileOpenEditor => 'Настройки редактора';

  @override
  String get screenSummaryTitle => 'Экран работает так';

  @override
  String get screenSummaryFind => 'Поиск текста';

  @override
  String get screenSummaryOcr => 'OCR';

  @override
  String get screenSummaryLevel => 'Уровень распознавания';

  @override
  String get screenSummaryPrep => 'Подготовка мелкого текста';

  @override
  String get screenSummaryCheckLines => 'Проверка строк';

  @override
  String get screenSummaryByModel =>
      'переводит модель распознавания («С картинки»)';

  @override
  String get screenOn => 'вкл.';

  @override
  String get screenOff => 'выкл.';

  @override
  String get screenOwnFindHelp =>
      'Только для экрана: настройки редактора не меняются.';

  @override
  String get screenOwnDetector => 'Поиск текста (экран)';

  @override
  String get screenOwnLevel => 'Уровень распознавания (экран)';

  @override
  String get screenOwnTextPrep => 'Подготовка мелкого текста (экран)';

  @override
  String get screenOwnCheckLines => 'Проверять строки блоков комиксов';

  @override
  String get screenOwnCheckLinesHelp =>
      'Перед чтением детектор строк PP-OCR переделывает неверно разрезанные строки (как в редакторе для комиксов).';

  @override
  String screenLevelUnavailable(String level) {
    return '«$level» (недоступен для этого языка)';
  }

  @override
  String screenOcrLevel(String level) {
    return 'уровень $level';
  }

  @override
  String get screenOcrDefaultJapanese => 'manga-ocr, крупный текст PP-OCR';

  @override
  String get screenOcrDefaultAuto => 'по письму: PP-OCR / manga-ocr';

  @override
  String screenOfflineAuto(String level) {
    return 'авто: $level';
  }

  @override
  String get screenOfflineQuick => 'быстрее';

  @override
  String screenOfflinePairProblem(String source, String target) {
    return 'Офлайн-переводчик на уровне «Низкое» (OPUS-MT) переводит только английский ↔ русский, а не $source → $target. Выберите уровень «Среднее» или выше (Index-Translate) в «Экран → Основное» или другой переводчик.';
  }

  @override
  String screenNotApprovedImages(String host) {
    return 'Отправка снимков экрана на $host не разрешена: ничего не отправлено. Выключите и включите экранный переводчик, чтобы ответить на вопрос.';
  }

  @override
  String screenNotApprovedText(String host) {
    return 'Отправка текста с экрана на $host не разрешена: ничего не отправлено. Выключите и включите экранный переводчик, чтобы ответить на вопрос.';
  }

  @override
  String screenErrorRead(String error) {
    return 'ошибка чтения: $error';
  }

  @override
  String screenErrorTranslate(String error) {
    return 'ошибка перевода: $error';
  }

  @override
  String screenPartial(int n, int missing) {
    return 'рамка $n: $missing блок. без перевода (ответ неполный)';
  }

  @override
  String get screenModeByEditor =>
      'Как в редакторе: способ чтения — как в редакторе (его настройки OCR). Свой способ для экрана — «Свои настройки для экрана».';

  @override
  String screenTranslatorEditor(String name) {
    return 'как в редакторе ($name)';
  }

  @override
  String get screenTranslatorByEditor =>
      'Как в редакторе: переводчик редактора с его уровнем. Открывает настройки, где в «Своих настройках для экрана» можно выбрать другой.';

  @override
  String get screenLastReading => 'Последнее чтение';

  @override
  String screenDetailsFind(String detector, String prep) {
    return 'Поиск текста: $detector; подготовка: $prep';
  }

  @override
  String screenDetailsOcr(String engines, String level) {
    return 'OCR: $engines; уровень: $level';
  }

  @override
  String get screenDetailsCheckLines =>
      'Строки проверялись (детектор строк PP-OCR).';

  @override
  String screenDetailsLanguages(String set, String told) {
    return 'Язык текста: $set; переводчику передан: $told';
  }

  @override
  String screenDetailsTranslator(String name) {
    return 'Переводит: $name.';
  }

  @override
  String screenDetailsCounts(
    int found,
    int read,
    int translated,
    int remembered,
    int ms,
  ) {
    return 'Блоков найдено $found, прочитано $read, переведено $translated (из памяти $remembered); $ms мс';
  }

  @override
  String get screenProfileOwnShort => 'Свои';

  @override
  String screenPackFailed(int frames, String error) {
    return 'общий запрос для рамок ($frames) не удался: $error. ⟳ на рамке или «По отдельности» в меню — прочитать каждую отдельно.';
  }

  @override
  String get screenReadApart => 'По отдельности';

  @override
  String get screenReadApartHelp =>
      'Рамки, у которых не удался общий запрос, читаются по одной (отдельный запрос на каждую).';

  @override
  String get screenWaitingWorker => 'Ожидает освобождения воркера';

  @override
  String get screenWaitingEditor => 'Ждёт завершения перевода в редакторе';

  @override
  String get phonePage => 'Страница';

  @override
  String get phoneMore => 'Ещё';

  @override
  String get phoneUi => 'Интерфейс на телефоне вертикально';

  @override
  String get phoneUiPhone => 'Для телефона';

  @override
  String get phoneUiDesktop => 'Как на компьютере (мельче)';

  @override
  String get phoneUiHelp =>
      '«Для телефона» — одна панель за раз (страницы, страница, текст), переключение внизу. «Как на компьютере» — то же окно, что на компьютере, уменьшенное под ширину экрана. Положенный боком телефон и так показывает интерфейс компьютера.';

  @override
  String get uiScale => 'Масштаб интерфейса';

  @override
  String get uiScaleHelp =>
      'Весь интерфейс мельче или крупнее: кнопки, панели, меню и диалоги, в любой раскладке и положении экрана. Масштаб страницы в просмотрщике — отдельно. 100 % — обычный размер.';

  @override
  String get immersive => 'Полный экран (скрыть строку состояния)';

  @override
  String get immersiveHelp =>
      'Строка состояния и кнопки навигации скрыты. Проведите от края экрана, чтобы ненадолго показать их; кнопки программы при этом сдвигаются и не закрываются.';

  @override
  String get screenOverlayNeeded =>
      'Переводчик экрана показывает шарик и переводы поверх других приложений. Android просит разрешить это один раз: в открывшихся настройках включите «Поверх других приложений» для Comic Translate Screen, вернитесь и включите переводчик экрана снова.';

  @override
  String get screenOverlayOpen => 'Открыть настройки';

  @override
  String get screenCaptureDenied =>
      'Запись экрана не разрешена: без неё переводчик экрана не видит, что переводить. Android спрашивает при каждом включении.';

  @override
  String get screenChooseHintTouch =>
      'Обведите текст пальцем. Касание без рисования, «Назад» или «Отмена» — выход.';

  @override
  String get screenMultiHintTouch =>
      'Обведите пальцем все нужные места, затем «Перевести». «Отмена» или «Назад» — выход.';

  @override
  String get screenPlateTouch => 'Касание перевода';

  @override
  String get screenPlateTap => 'Нажатие убирает';

  @override
  String get screenPlateSwipe => 'Свайп вверх убирает, удержание — оригинал';

  @override
  String get screenPlateThrough => 'Проходит в приложение под ним';

  @override
  String get screenNotificationText =>
      'Переводчик экрана включён. «Стоп» выключает его.';

  @override
  String get screenNotificationStop => 'Стоп';

  @override
  String get backupPassword => 'Пароль файла';

  @override
  String get backupPasswordAgain => 'Пароль ещё раз';

  @override
  String get backupPasswordHelp =>
      'Не меньше 6 знаков. Без пароля файл не открыть — запомните его.';

  @override
  String get backupPasswordShort => 'Не меньше 6 знаков.';

  @override
  String get backupPasswordMismatch => 'Пароли не совпадают.';

  @override
  String backupSaved(String where) {
    return 'Сохранено: $where';
  }

  @override
  String get backupWrongPassword => 'Пароль не подходит к этому файлу.';

  @override
  String get backupBadFile =>
      'Это не файл переноса Comic Translate Screen (или он повреждён).';

  @override
  String backupFailed(String error) {
    return 'Не получилось: $error';
  }

  @override
  String get settingsTransfer => 'Экспорт и импорт';

  @override
  String get transferHint =>
      'Перенести настройки вместе с ключами и своими серверами или поделиться ими — раздел «Экспорт и импорт».';

  @override
  String get transferExportTitle => 'Экспорт';

  @override
  String get transferExportHelp =>
      'Выберите, что положить в файл. Без ключей файлом можно делиться: секретного в нём нет (только адреса своих серверов, если их выбрать).';

  @override
  String get transferAll => 'Всё / ничего';

  @override
  String get transferPartComic => 'Переводчик комиксов';

  @override
  String get transferPartComicHelp =>
      'Распознавание, перевод, очистка, текст, увеличение, экспорт, обмен с чатом, языки и выбранные модели (сами файлы моделей не переносятся).';

  @override
  String get transferPartScreen => 'Экранный переводчик';

  @override
  String get transferPartScreenHelp =>
      'Его вид, меню, распознавание и перевод.';

  @override
  String get transferPartServers => 'Свои серверы и шаблоны';

  @override
  String get transferPartServersHelp =>
      'Подключения «Своего сервера», шаблоны запросов и промпты (без ключей).';

  @override
  String get transferPartKeys => 'Ключи API';

  @override
  String get transferPartKeysHelp =>
      'Только под паролем: без него их не откроет никто.';

  @override
  String get transferPartInterface => 'Интерфейс и клавиши';

  @override
  String get transferPartInterfaceHelp =>
      'Язык, тема, панели, сочетания клавиш.';

  @override
  String get transferExport => 'Сохранить в файл…';

  @override
  String get transferNothing => 'Выберите хотя бы что-то одно.';

  @override
  String get transferImportTitle => 'Импорт';

  @override
  String get transferImportHelp =>
      'Откройте файл: программа покажет, что в нём, и применит только отмеченное — целиком или никак. Папка моделей, видеокарта, недавние проекты и вид на телефоне остаются свои.';

  @override
  String get transferOpen => 'Открыть файл…';

  @override
  String transferFrom(String program) {
    return 'Сделан в: $program';
  }

  @override
  String get transferApply => 'Применить отмеченное';

  @override
  String transferApplied(String parts) {
    return 'Применено: $parts';
  }

  @override
  String get saveCopy => 'Сохранить копию…';

  @override
  String get saveLogs => 'Сохранить логи…';

  @override
  String get screenNotificationBall => 'Вернуть шарик';

  @override
  String get passwordShow => 'Показать пароль';

  @override
  String get passwordHide => 'Скрыть пароль';

  @override
  String get transferShare => 'Для передачи другим';

  @override
  String get transferLegacy =>
      'Резервная копия прежней сборки: всё в ней под паролем.';

  @override
  String transferRollbackFailed(String cause, String left) {
    return 'Импорт прервался ($cause), и вернуть прежнее не удалось для: $left. Проверьте их (ключи — в настройках серверов) или импортируйте файл ещё раз.';
  }

  @override
  String get screenMenuFit => 'Размер меню шарика';

  @override
  String get screenMenuScroll => 'Обычный (где не влезает — прокрутка)';

  @override
  String get screenMenuShrink =>
      'Мельче: целиком по короткой стороне, одинаково в обоих положениях';

  @override
  String get screenMenuFitHelp =>
      'Обычный: на телефоне боком меню прокручивается пальцем (или колесом мыши). Мельче: меню рисуется так, чтобы целиком влезало по короткой стороне экрана — одного размера и в портрете, и в альбоме.';

  @override
  String get screenSourceAuto => 'Авто (по буквам)';

  @override
  String get screenSourceHelp =>
      'На экране часто другой язык, чем в комиксах: японская манга, а в программе стоит английский. «Авто (по буквам)» узнаёт язык по буквам: японский, китайский, корейский, кириллица, латиница. Языки одного алфавита (английский, французский, испанский…) так не различить — для них выберите сам язык.';

  @override
  String get transferShareHelp =>
      'Без ключей. Во всех адресах настроек убираются логин, «#…» и параметры после «?». В файле остаются: адреса серверов, промпты и ваши инструкции, выбранные модели и языки. Просмотрите файл, прежде чем отдавать.';

  @override
  String get modelsInstalledOnly => 'Только скачанные';

  @override
  String get modelsNothingFound => 'Ни одна модель не подходит под поиск.';

  @override
  String get modelsSearchClear => 'Очистить поиск';

  @override
  String get modelsSearchLocal =>
      'Поиск: название, язык, назначение, файл, сайт или лицензия';

  @override
  String get cleanupChats => 'Чаты (библиотека чатов)';

  @override
  String get cleanupExchange => 'Папки обмена с чатом вручную';

  @override
  String get cleanupAutosave => 'Автосохранение проекта';

  @override
  String get cleanupKeysHelpAndroid =>
      'Из защищённого хранилища телефона: их придётся вводить заново.';

  @override
  String get cleanupHelp2 =>
      'Удалить на выбор то, что программа хранит здесь: ключи, историю, журналы, кэш… Для моделей — своя кнопка. «Удалить программу…» удаляет саму программу — вместе с моделями или оставив их.';

  @override
  String get modelsCleanupOpen => 'Очистить модели…';

  @override
  String get modelsCleanupTitle => 'Удалить скачанные модели?';

  @override
  String modelsCleanupBody(String n, String size) {
    return 'Моделей: $n, всего $size. Их можно скачать снова в «Настройки → Модели».';
  }

  @override
  String get modelsCleanupNone => 'Скачанных моделей нет.';

  @override
  String modelsCleanupDone(String size) {
    return 'Модели удалены: $size.';
  }

  @override
  String get uninstallOpen => 'Удалить программу…';

  @override
  String get uninstallTitle => 'Удаление программы';

  @override
  String get uninstallWithModels => 'Вместе с моделями';

  @override
  String get uninstallWithModelsHelp =>
      'Удаляется всё: программа, настройки, ключи, история и скачанные модели.';

  @override
  String get uninstallKeepModels => 'Оставить модели';

  @override
  String get uninstallKeepModelsHelp =>
      'Удаляется всё, кроме скачанных моделей: если поставить программу снова, качать их заново не придётся.';

  @override
  String get uninstallAndroidKeep =>
      'В системном окне отметьте «Сохранить данные приложения», если оно это предлагает: в них останутся только модели.';

  @override
  String get uninstallConfirm => 'Удалить';

  @override
  String get uninstallWindowsSteps =>
      'Программа закроется, а через несколько секунд удалятся её файлы и данные. Папка данных удаляется целиком, только если это папка программы по умолчанию; из своей папки данных (CTS_DATA_DIR) удаляются только файлы программы. Удаляются ключи только этой папки данных: у копии программы с другой папкой они останутся.';

  @override
  String get uninstallWindowsByHand =>
      'В папке программы нет списка её файлов (cts-files.txt, он есть в архиве начиная с этой версии): папка откроется в Проводнике, удалите её сами.';

  @override
  String get uninstallAndroidPlain =>
      'Откроется системное окно удаления; пока вы не подтвердите удаление там, ничего не удаляется.';

  @override
  String get uninstallAndroidClearFirst =>
      'Сначала удалить всё, кроме моделей (ключи, настройки, историю). Это нельзя отменить, даже если потом отменить удаление в системном окне.';

  @override
  String get uninstallClearAndDelete => 'Очистить и удалить';

  @override
  String get screenOpenRecognition => 'Настройки распознавания';

  @override
  String get screenPlateWholeScreen =>
      'В любом месте экрана: удержание — весь оригинал, свайп вверх — убрать всё';

  @override
  String get screenPlateTouchHelp2 =>
      'Разовый перевод уходит, следящий прячется до смены текста. «Свайп вверх»: пока палец (или кнопка мыши) держит перевод, виден оригинал; отпустили — перевод вернулся. «В любом месте экрана»: то же сразу для всех переводов — касанием или свайпом где угодно, хоть по игре (удобно, когда телефон в одной руке); пока на экране есть перевод, приложение под ним касаний не получает, шарик и меню работают как обычно. «Проходит»: касания и щелчки достаются приложению под переводом (на Android переводы тогда слегка прозрачны).';

  @override
  String get screenPartPlate => 'Плашка';

  @override
  String get screenPartDisplay => 'Показ и касания';

  @override
  String get screenPartFrames => 'Рамки';

  @override
  String get screenWholeAreaHint =>
      'Обведите то, что «Перевести весь экран» будет брать вместо всего экрана (например, окно игры без строки браузера); на телефоне — для того положения, в котором он сейчас. «Отмена» — оставить как было.';

  @override
  String get screenWholeAreaSet =>
      'Задать область «весь экран»: обвести, что брать вместо всего экрана';

  @override
  String get screenWholeAreaReset => 'Сбросить: снова весь экран';

  @override
  String get screenWholeAreaTitle => 'Область «весь экран»';

  @override
  String get screenWholeAreaHelp =>
      '«Перевести весь экран» может брать не весь экран, а вашу область: например, окно игры без строки браузера или без значков телефона. Задаётся кнопкой ✎ рядом в меню шарика; на телефоне — отдельно для вертикального и горизонтального положения.';

  @override
  String get screenWholeAreaNone => 'Не задана — берётся весь экран.';

  @override
  String get screenWholeAreaKept => 'Область задана';

  @override
  String get screenWholeAreaPortrait => 'Вертикально: область задана';

  @override
  String get screenWholeAreaLandscape => 'Горизонтально: область задана';

  @override
  String get screenWholeAreaResetShort => 'Сбросить';

  @override
  String get screenWholeNoBars => 'Без строки состояния и нижней панели';

  @override
  String get screenWholeNoBarsHelp =>
      'Если своя область не задана, «весь экран» на телефоне не берёт строку состояния (часы, проценты, значки), нижнюю панель и вырез. Некоторые телефоны сообщают их размер неточно — тогда выключите.';

  @override
  String get screenEditHint =>
      'Нарисованную рамку: тянуть внутри — передвинуть, за уголок — растянуть, × — убрать.';

  @override
  String get screenEditHintTouch =>
      'Нарисованную рамку: вести пальцем внутри — передвинуть, за уголок — растянуть, × — убрать.';

  @override
  String get screenEditBack => 'Шаг назад';

  @override
  String get screenEditForth => 'Шаг вперёд';

  @override
  String get settingsProfiles => 'Профили и шаблоны';

  @override
  String get profilesTitle => 'Профили перевода';

  @override
  String get profilesHelp =>
      'Переводчик и распознавание, сохранённые под именем и переключаемые одним нажатием: например, «Мой ключ» и «DeepSeek» — на случай, если ключ отвалится. Переключаются здесь, рядом с переводчиком в редакторе и в меню шарика. Ключи остаются, где были: профиль называет переводчик и подключение, но не хранит ключ.';

  @override
  String get profilesForScreenOwn =>
      'У экрана свои настройки: здесь профиль берётся с экрана и применяется к экрану.';

  @override
  String get profilesForScreenEditor =>
      'Экран работает как в редакторе: профиль здесь меняет настройки редактора, и экран следует за ними.';

  @override
  String get profilesNone =>
      'Профилей пока нет. Настройте переводчик и распознавание как нужно и сохраните их как профиль.';

  @override
  String get profilesApply => 'Применить';

  @override
  String get profilesUpdate => 'Обновить текущими';

  @override
  String get profilesRename => 'Переименовать';

  @override
  String get profilesDelete => 'Удалить';

  @override
  String get profilesUndo => 'Вернуть';

  @override
  String get profilesSave => 'Сохранить текущие как профиль…';

  @override
  String get profilesName => 'Имя профиля';

  @override
  String get profilesSaveFromEditor =>
      'Переводчик и распознавание редактора, как они сейчас.';

  @override
  String get profilesSaveFromScreen =>
      'Переводчик и распознавание экрана, как он работает сейчас.';

  @override
  String get profilesNameTaken => 'Профиль с таким именем уже есть';

  @override
  String profilesSaved(String name) {
    return 'Профиль «$name» сохранён';
  }

  @override
  String profilesApplied(String name) {
    return 'Профиль «$name» применён';
  }

  @override
  String profilesDeleted(String name) {
    return 'Профиль «$name» удалён';
  }

  @override
  String profilesSummary(String translator, String reader) {
    return 'Переводчик: $translator · Распознавание: $reader';
  }

  @override
  String profilesSummaryImage(String reader) {
    return 'С картинки: $reader';
  }

  @override
  String get profilesManage => 'Профили…';

  @override
  String get profilesSwitch =>
      'Профили перевода: переключить переводчик и распознавание';

  @override
  String profilesSwitchNow(String name) {
    return 'Профиль перевода: $name';
  }

  @override
  String get screenProfileUse =>
      'Профиль перевода: переводчик и распознавание сразу (для своих настроек экрана или для редактора, за которым он следует)';

  @override
  String get guideTitle => 'Мини-гайд';

  @override
  String get guideSkip => 'Пропустить';

  @override
  String get guideNever => 'Больше не показывать';

  @override
  String get guideBack => 'Назад';

  @override
  String get guideNext => 'Далее';

  @override
  String get guideDone => 'Готово';

  @override
  String get guideShow => 'Показать мини-гайд';

  @override
  String get guideWelcomeTitle => 'Добро пожаловать!';

  @override
  String get guideWelcomeText =>
      'Comic Translate Screen переводит комиксы и мангу целыми главами, а экранный переводчик — игры, сайты и видео прямо поверх экрана. Несколько шагов — и вы знаете, где что.';

  @override
  String get guideOpenTitle => 'Откройте страницы';

  @override
  String get guideOpenText =>
      'Кнопка с папкой слева вверху: файлы, папка или сохранённый проект. Страницы появятся в списке.';

  @override
  String get guideTranslatorTitle => 'Языки и переводчик';

  @override
  String get guideTranslatorText =>
      'Вверху выберите язык оригинала и перевода. Рядом — чем переводить: свой ключ, свой сервер или офлайн-переводчик; нажмите на него, чтобы настроить. Значок закладок переключает сохранённые профили.';

  @override
  String get guideTranslateTitle => 'Переведите';

  @override
  String get guideTranslateText =>
      '«Перевести» — вся глава или выбранные страницы. Текст можно поправить в панели текста, а готовые страницы сохранить кнопкой «Экспорт».';

  @override
  String get guideScreenTitle => 'Экранный переводчик';

  @override
  String get guideScreenText =>
      'Кнопка 文A включает перевод поверх других программ и игр. Появится шарик: касание — меню, двойное касание — весь экран, удержание — оригинал. Обведите область или включите «Следить» — она переведётся снова, когда изменится.';

  @override
  String get guideSettingsTitle => 'Настройки и помощь';

  @override
  String get guideSettingsText =>
      'Шестерёнка — все настройки, в них есть поиск. Там же «Профили и шаблоны», «Экспорт и импорт» для переноса на другое устройство и справка. Этот гайд можно открыть снова в «Настройки → Общие».';

  @override
  String get backupOfferTitle => 'Сначала сохранить копию?';

  @override
  String get backupOfferUninstall =>
      'Программа удалит свои настройки, ключи и историю. Отменить удаление нельзя.';

  @override
  String get backupOfferClear =>
      'Выбранные данные удалятся без возможности вернуть. Настройки и профили можно сначала сохранить в файл и потом вернуть «Импортом».';

  @override
  String get backupOfferWhat =>
      'В копии сохранятся настройки комиксов и экрана, свои серверы, интерфейс и профили перевода. История и сохранённые шаблоны настроек в копию не входят.';

  @override
  String get backupOfferPassword => 'Пароль для ключей (если нужны в копии)';

  @override
  String get backupOfferPasswordHelp =>
      'Без пароля ключи API в копию не попадут. С паролем (от 6 знаков) — попадут, закрытые им.';

  @override
  String get backupOfferWithout => 'Без копии';

  @override
  String get backupOfferSave => 'Сохранить копию…';

  @override
  String get fontSampleDefault => 'Эй! Ты это видел?!';

  @override
  String get fontSampleLabel => 'Текст для примера';

  @override
  String get fontAll => 'Все шрифты…';

  @override
  String get fontGalleryTitle => 'Шрифты';

  @override
  String get fontPlaceAll => 'Все';

  @override
  String get fontPlaceHere => 'Есть в программе';

  @override
  String get fontPlaceCatalog => 'Для скачивания';

  @override
  String get fontKindSpeech => 'Речь';

  @override
  String get fontKindCaptions => 'Подписи';

  @override
  String get fontKindHandwriting => 'Рукописные';

  @override
  String get fontKindShouts => 'Крики и звуки';

  @override
  String get fontKindTech => 'Техно';

  @override
  String get fontKindOwn => 'Свои';

  @override
  String fontDownload(String size) {
    return 'Скачать ($size МБ)';
  }

  @override
  String fontDownloadAll(String size) {
    return 'Скачать все ($size МБ)';
  }

  @override
  String fontDownloadFailed(String font, String error) {
    return 'Шрифт $font не скачан: $error';
  }

  @override
  String get fontCatalogNote =>
      'Шрифты для скачивания бесплатные (SIL Open Font License), из коллекции Google Fonts на GitHub; каждый ложится в папку шрифтов программы.';

  @override
  String get fontNoneHere => 'Здесь шрифтов нет';

  @override
  String get workTitle => 'Ход работы';

  @override
  String get workEmpty =>
      'Пока ничего не запускалось: здесь по шагам видно, что делают «Перевести» и отдельные шаги.';

  @override
  String workRunStart(String pages) {
    return 'Начало: страниц — $pages';
  }

  @override
  String workStepStart(String step, String pages) {
    return '$step: страниц — $pages';
  }

  @override
  String workPage(String n, String of, String name) {
    return 'Страница $n из $of: $name';
  }

  @override
  String workRunEnd(String done, String skipped, String time) {
    return 'Готово: страниц — $done, пропущено — $skipped, за $time';
  }

  @override
  String workRunStopped(String time) {
    return 'Остановлено через $time';
  }

  @override
  String get workStepEnd => 'Шаг закончен';

  @override
  String get workStepFailed => 'Шаг прервался (ошибка или остановлен вручную)';

  @override
  String workDownload(String model, String size) {
    return 'Скачиваю модель $model ($size МБ)';
  }

  @override
  String workDownloaded(String model) {
    return 'Модель $model скачана';
  }

  @override
  String workSent(String host, String blocks) {
    return 'Отправлено на $host: пузырей — $blocks';
  }

  @override
  String workSentPictures(String host, String blocks, String pictures) {
    return 'Отправлено на $host: пузырей — $blocks, картинок — $pictures';
  }

  @override
  String workReadSent(String host, String blocks) {
    return 'Распознаю на $host: пузырей — $blocks';
  }

  @override
  String get ocrLanguagesAndModels => 'Языки и модели';

  @override
  String get ocrLanguagesLevels =>
      'В списке указаны базовые модели. Для английского, японского, корейского и китайского также доступны «Средний», «Высокий» и «Ультра». В режиме «Авто» уровень применяется к подходящим блокам по их языку.';

  @override
  String get ocrWindowsLanguages =>
      'Языки, доступные с установленными в Windows пакетами OCR.';

  @override
  String get ocrNoWindowsLanguages =>
      'Не удалось получить установленные в Windows языки OCR.';

  @override
  String get ocrLanguagesDependOnModel =>
      'Поддерживаемые языки зависят от выбранной модели или чата.';

  @override
  String workReadSentModel(String host, String model, String blocks) {
    return 'Распознавание на $host · модель $model · блоков: $blocks';
  }

  @override
  String workOcrModel(String model, String blocks) {
    return 'OCR · $model · блоков: $blocks';
  }

  @override
  String workTranslationModel(String model, String blocks) {
    return 'Перевод · $model · блоков: $blocks';
  }

  @override
  String workOcrLevel(String level, String blocks) {
    return 'Применённый уровень · $level · блоков: $blocks';
  }

  @override
  String workOcrAlternatives(String blocks) {
    return 'Сохранены варианты OCR · блоков: $blocks';
  }

  @override
  String get workOcrHighPartial => 'Высокий без быстрой проверки';

  @override
  String get aboutLocalChanges => 'Локальные изменения';

  @override
  String workAnswer(String time) {
    return 'Ответ пришёл за $time';
  }

  @override
  String workRetry(String attempt) {
    return 'Не вышло, пробую ещё раз (попытка $attempt)';
  }

  @override
  String get workResend => 'Переспрашиваю пузыри, пропущенные в ответе';

  @override
  String workFailed(String page, String error) {
    return 'Страница $page: $error';
  }

  @override
  String workScreenRead(String blocks, String time) {
    return 'Экран прочитан: пузырей — $blocks, за $time';
  }

  @override
  String get workScreenEmpty => 'На экране не нашлось, что переводить';

  @override
  String get workScreenTitle => 'Ход последнего чтения';

  @override
  String workSeconds(String s) {
    return '$s с';
  }

  @override
  String workScreenFailed(String error) {
    return 'Чтение не удалось: $error';
  }

  @override
  String get fontPlaceFavorites => 'Избранные';

  @override
  String get fontStar => 'В избранное';

  @override
  String get fontUnstar => 'Убрать из избранного';

  @override
  String get fontDelete => 'Удалить шрифт';

  @override
  String fontDeleteAsk(String font) {
    return 'Удалить шрифт $font? Его файл удалится из папки шрифтов программы; уже нарисованные им страницы не изменятся.';
  }

  @override
  String fontDeleteBusy(String font) {
    return 'Шрифт $font не удалён: его файл занят (читается или открыт в другой программе). Попробуйте ещё раз через минуту.';
  }

  @override
  String get projectNameTitle => 'Имя проекта';

  @override
  String get projectNameHelp =>
      'Проект хранится в папке проектов программы (или в её подпапке) и виден на странице «Проекты». Чтобы положить копию в другое место, используйте «Экспорт».';

  @override
  String get orientation => 'Поворот экрана';

  @override
  String get orientationAuto => 'Вместе с телефоном';

  @override
  String get orientationPortrait => 'Всегда вертикально (вид для телефона)';

  @override
  String get orientationLandscape =>
      'Всегда горизонтально (вид как на компьютере)';

  @override
  String get orientationHelp =>
      'Закрепляет экран программы вертикально или горизонтально, как бы ни был повёрнут телефон. Вертикально показывается вид для телефона, горизонтально — вид как на компьютере.';

  @override
  String get pageTick => 'Отметить для шагов';

  @override
  String get pageUntick => 'Снять отметку';

  @override
  String get pageGridHintTouch =>
      'Касание отмечает страницу для шагов (Найти текст, Распознать, Перевести…), двойное касание открывает её, долгое нажатие поднимает её, чтобы переставить; ⋮ — меню страницы (удалить и другое).';

  @override
  String get memoryButton => 'Память (ОЗУ)';

  @override
  String get memoryUnknown => 'Система не сообщает, сколько памяти занято.';

  @override
  String memoryLineHelp(String minutes) {
    return 'График за последние $minutes мин; верх графика — вся память устройства. Толстая линия — сколько памяти занято на всём устройстве. Тонкая — сколько из этого занимает сама программа. Если толстая линия подходит к самому верху — выгрузите модели или закройте другие программы и вкладки, пока память не кончилась.';
  }

  @override
  String openFailed(String error) {
    return 'Не удалось открыть: $error';
  }

  @override
  String get openingFolder => 'Беру файлы из папки…';

  @override
  String get homeTaglinePhone => 'Перевод комиксов на вашем телефоне';

  @override
  String get privacyLocalBadgePhone => 'На этом устройстве';

  @override
  String get screenOwnTabsHelp =>
      'Ниже — та же вкладка «Распознавание», что у комиксов; здесь она меняет только экранный переводчик. Переводчик — в следующей вкладке «Переводчик».';

  @override
  String get recoveryEvery => 'Копия несохранённой работы на случай сбоя';

  @override
  String everySeconds(String n) {
    return 'Каждые $n с';
  }

  @override
  String everyMinutes(String n) {
    return 'Каждые $n мин';
  }

  @override
  String get recoveryEveryHelp =>
      'Работа, ещё не сохранённая в проект, копируется через 5 секунд после открытия страниц, а дальше — так часто. Если программа закроется сама, при следующем запуске она предложит восстановить работу. Чаще — меньше теряется, немного больше записи на диск.';

  @override
  String get incognitoOn => 'Режим инкогнито';

  @override
  String get incognitoOff => 'Выйти из инкогнито';

  @override
  String get incognitoStart => 'Включить';

  @override
  String get incognitoBadge => 'Включён режим инкогнито';

  @override
  String get incognitoLeave => 'Выйти и удалить';

  @override
  String get incognitoOnBody =>
      'Программа работает как обычно. Когда вы выйдете из инкогнито, всё сделанное за это время удалится: открытые страницы и их копии, история переводчика и экранного переводчика, недавние проекты и языки, строки журнала. Изменённые настройки и ключи останутся; сохранённые вами проекты и экспорт тоже. Если программа закроется сама, при следующем запуске она спросит, что делать с этим сеансом.';

  @override
  String incognitoOffBody(String pages) {
    return 'Открытые страницы ($pages) закроются, всё сделанное в инкогнито удалится. Сохранённые вами проекты и экспорт останутся.';
  }

  @override
  String get incognitoCrashTitle => 'Сеанс инкогнито прервался';

  @override
  String incognitoCrashBody(String time, String pages) {
    return 'Программа закрылась во время инкогнито (начато $time). Работа из него пока сохранена: страниц — $pages. Восстановить её и остаться в инкогнито или удалить всё из этого сеанса?';
  }

  @override
  String incognitoCrashBodyNoWork(String time) {
    return 'Программа закрылась во время инкогнито (начато $time). Сделанное в нём сейчас будет удалено.';
  }

  @override
  String get incognitoCrashRestore => 'Восстановить и остаться';

  @override
  String get incognitoCrashRemove => 'Удалить всё';

  @override
  String get workHelp => 'Справка: работа и сохранность';

  @override
  String get systemFont => 'Системный шрифт';

  @override
  String get screenFont => 'Шрифт переводов';

  @override
  String get screenAutoFont => 'Подбирать шрифт под оригинал';

  @override
  String get screenAutoFontHelp =>
      'Каждому переводу — шрифт из выбранного набора, больше всего похожий на буквы оригинала (текст рисуется каждым шрифтом и сравнивается по форме букв). Выключено — шрифт выше.';

  @override
  String get languageTemplate => 'Файл для перевода';

  @override
  String get languageTemplateFrom => 'Переводить с';

  @override
  String get languageTemplateSaved =>
      'Сохранено. Отдайте файл чату с нейросетью, чтобы он перевёл его на ваш язык, а ответ загрузите кнопкой «Загрузить язык».';

  @override
  String get languageLoad => 'Загрузить язык';

  @override
  String languageLoadFailed(String why) {
    return 'Язык не загрузился: $why';
  }

  @override
  String languageLoaded(String name, String taken, String left) {
    return 'Включён язык $name: переведено строк — $taken, остались на исходном языке — $left.';
  }

  @override
  String get languageOwnHelp =>
      'Свой язык: «Файл для перевода» сохраняет все строки программы на английском или русском и что нужно сохранить — для чата с нейросетью. Ответ загрузите кнопкой «Загрузить язык». Пропущенная строка или строка, потерявшая имя в фигурных скобках, останется на исходном языке. Когда в программе появятся новые строки, кнопка «Недостающие строки» сохранит только их: загрузите перевод — он допишется к вашему языку.';

  @override
  String get languageFirstTitle => 'Язык';

  @override
  String get languageFirstHelp =>
      'Выберите язык программы. Его можно сменить в «Настройки → Общие», там же можно добавить свой язык.';

  @override
  String get orientationPortraitShort => 'Вертикально';

  @override
  String get orientationLandscapeShort => 'Горизонтально';

  @override
  String languageMissing(String count) {
    return 'Недостающие строки ($count)';
  }

  @override
  String get backAgainToExit =>
      'Нажмите «Назад» ещё раз, чтобы закрыть программу';

  @override
  String get fontSetManga => 'Манга';

  @override
  String get fontSetManhwa => 'Манхва и вебтуны';

  @override
  String get fontSetComics => 'Комиксы';

  @override
  String get fontSetScreen => 'Screen Translator';

  @override
  String get fontSetAll => 'Все шрифты';

  @override
  String get fontSetMatchFrom => 'Подбирать из набора';

  @override
  String get fontSets => 'Наборы шрифтов';

  @override
  String get fontSetsHelp =>
      'Подбор похожего шрифта ищет только среди шрифтов выбранного набора. Набор — ваш список шрифтов: для манги, манхвы, Screen Translator — как вам удобно. «Все шрифты» — все шрифты программы и добавленные вами, кроме шрифтов-эффектов (с текстурой, трещинами, подтёками, пикселями): сам подбор их не выбирает, но в свой набор их можно добавить. Чем меньше шрифтов в наборе, тем быстрее подбор.';

  @override
  String get fontSetNew => 'Новый набор';

  @override
  String get fontSetName => 'Название набора';

  @override
  String fontSetCount(String count) {
    return 'Выбрано шрифтов: $count';
  }

  @override
  String get fontSetDelete => 'Удалить набор';

  @override
  String get fontSetReset => 'Вернуть исходные наборы';

  @override
  String get fontSetResetConfirm =>
      'Вернуть исходные наборы? Ваши изменения в них и ваши собственные наборы пропадут.';

  @override
  String get fontSetPickAll => 'Выбрать все';

  @override
  String get fontSetPickNone => 'Снять все';

  @override
  String get fontSetEmpty => 'Нет шрифтов: подбор пойдёт из всех';

  @override
  String get textCaseAsIs => 'Как дал переводчик';

  @override
  String get textCaseLower => 'все строчные';

  @override
  String get screenPartTranslator => 'Переводчик';

  @override
  String get screenTranslatorUnused =>
      'Включено «С картинки»: чат или модель распознавания читает и переводит одним запросом — эти настройки не используются.';

  @override
  String get screenTranslatorTabHelp =>
      'Те же настройки переводчика, что у комиксов; здесь они меняют только экранный переводчик. Подключения, ключи и модель переводчика — общие.';

  @override
  String get hyphenMark => 'Знак переноса';

  @override
  String get hyphenMarkHelp =>
      'Чем заканчивается первая часть перенесённого слова. Пусто — «-».';

  @override
  String get screenHyphenateHelp =>
      'Длинные русские слова переносятся по слогам со знаком. Выключено — слова не разрываются, буквы становятся меньше.';

  @override
  String get screenQuickColours => 'Быстрые плашки:';

  @override
  String screenQuickSet(String n) {
    return 'Сделать быстрой $n';
  }

  @override
  String get screenQuickReset => 'Снова тёмная и светлая';

  @override
  String get screenQuickHelp =>
      'Два кружка в меню шарика и первые два варианта выше — быстрые плашки: подберите цвета выше и сделайте их быстрой 1 или 2.';

  @override
  String get networkTitleImages => 'Отправлять картинки через сеть?';

  @override
  String sendsImagesWarning(String host) {
    return 'Отправляет картинки с текстом за пределы компьютера: $host';
  }

  @override
  String get chatNoFrames =>
      'На страницах нет рамок: через чат текст не ищется. Нарисуйте рамки или сначала найдите текст («Найти текст»).';

  @override
  String chatSummary(int pages, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      pages,
      locale: localeName,
      other: '$pages страницы',
      many: '$pages страниц',
      few: '$pages страницы',
      one: '$pages страница',
    );
    String _temp1 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count реплики',
      many: '$count реплик',
      few: '$count реплики',
      one: '$count реплика',
    );
    return '$_temp0 · $_temp1';
  }

  @override
  String chatSummaryPictures(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count картинки',
      many: '$count картинок',
      few: '$count картинки',
      one: '$count картинка',
    );
    return ' · $_temp0';
  }

  @override
  String get chatSendToChat => 'Отправить в чат';

  @override
  String get chatSendToChatHelp =>
      'Инструкция и картинки одним действием: выберите в списке приложение чата (ChatGPT, DeepSeek, Claude…).';

  @override
  String get chatCopyForChat => 'Копировать для чата';

  @override
  String get chatCopyForChatHelp =>
      'Инструкция (файлом prompt.txt) и картинки вместе: одно Ctrl+V в поле чата прикрепит всё.';

  @override
  String chatCopiedForChat(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count картинки',
      many: '$count картинок',
      few: '$count картинки',
      one: '$count картинка',
      zero: 'без картинок',
    );
    return 'Скопировано: инструкция и $_temp0. Вставьте в чат через Ctrl+V. Если чат не принимает файл .txt — «Копировать инструкцию».';
  }

  @override
  String get chatSent =>
      'Отправлено в список «Поделиться». Вернувшись, вставьте ответ чата ниже.';

  @override
  String get chatShareFailed => 'Не удалось открыть список «Поделиться».';

  @override
  String get chatZip => 'ZIP…';

  @override
  String get chatZipTooltip =>
      'Всё одним ZIP-файлом: одна загрузка в чат вместо нескольких файлов';

  @override
  String get chatZipTitle => 'Сделать ZIP';

  @override
  String get chatZipHelp =>
      'Отметьте, что отправить. Не каждый чат открывает ZIP (ChatGPT открывает); если ваш не открывает — нажмите «Файлами»: те же файлы без архива.';

  @override
  String get chatZipPrompt => 'Инструкция (prompt.txt)';

  @override
  String get chatZipText => 'Реплики с метками (ALL.txt)';

  @override
  String get chatZipPictures => 'Картинки пузырей';

  @override
  String get chatZipPages => 'Страницы целиком';

  @override
  String get chatZipMake => 'Сделать';

  @override
  String get chatZipCopied =>
      'chat.zip готов и скопирован: вставьте его в чат через Ctrl+V (он есть и в папке обмена).';

  @override
  String get chatZipMade => 'chat.zip готов: он лежит в папке обмена.';

  @override
  String get chatMaximize => 'Развернуть на всё окно';

  @override
  String get chatRestore => 'Уменьшить окно';

  @override
  String modelProgress(String percent, String done, String total) {
    return '$percent % · $done из $total';
  }

  @override
  String get modelLinks => 'Ссылки';

  @override
  String get modelLinksTooltip =>
      'Скачать файлы самому (в браузере) и импортировать';

  @override
  String modelLinksTitle(String name) {
    return 'Файлы «$name»';
  }

  @override
  String get modelLinksHelp =>
      'Если загрузка в программе не идёт, скачайте каждый файл в браузере с любого из его адресов (это один и тот же файл; второй и дальше — зеркала), затем нажмите «Импорт с диска» и выберите файлы. Программа сверит контрольную сумму каждого файла.';

  @override
  String get modelLinkMirror => 'зеркало';

  @override
  String get modelLinkCopy => 'Копировать адрес';

  @override
  String get modelLinkOpen => 'Открыть в браузере';

  @override
  String get modelLinkCopied => 'Адрес скопирован';

  @override
  String memoryNeedStepwise(String need) {
    return 'Нынешним настройкам нужно около $need (программа и самая большая нейросеть одного шага: каждый шаг загружает свою отдельно).';
  }

  @override
  String get unloadBetweenSteps => 'Выгружать модели перед следующим шагом';

  @override
  String get unloadBetweenStepsHelp =>
      'Для устройств с малым объёмом памяти: в памяти только нейросеть одного шага. Медленнее: модели загружаются заново для каждой страницы.';

  @override
  String get unloadBetweenStepsInfo =>
      'Обычно нейросети всех шагов (поиск текста, чтение, перевод, маска букв, очистка) загружены вместе, пока обрабатываются страницы: так быстрее всего, но их память складывается. Со включённой настройкой перед каждым шагом нейросети прошлого шага выгружаются, и шаг загружает свою. Нужна память самой большой из них, а не всех вместе. Зато каждая страница загружает модели заново, а это секунды на шаг (на телефоне дольше). Включайте, если программа закрывается сама или телефон выгружает её из-за нехватки памяти.';

  @override
  String get transferPartTemplates => 'Шаблоны настроек';

  @override
  String get transferPartTemplatesHelp =>
      'Сохранённые вами шаблоны («для манги», «для игры»…): добавятся к шаблонам на другом устройстве, одноимённый заменится.';

  @override
  String get chatContinue => 'Продолжить в новом чате';

  @override
  String get chatContinueTooltip =>
      'Переписка стала слишком длинной или хочется сменить модель: короткий пакет перенесёт имена и тон в новый чат';

  @override
  String get chatContinueAskSummary => 'Попросить сводку у старого чата';

  @override
  String get chatContinueAskSummaryHelp =>
      'Копирует запрос для старого чата: вставьте его туда, а ответ — в поле ниже.';

  @override
  String get chatContinueSummaryField => 'Сводка старого чата (необязательно)';

  @override
  String get chatContinueCopy => 'Копировать пакет';

  @override
  String get chatContinueCopied =>
      'Пакет скопирован: вставьте его в новый чат.';

  @override
  String get chatContinueSummaryCopied =>
      'Запрос скопирован: вставьте его в старый чат.';

  @override
  String chatContinueLead(String source, String target) {
    return 'Мы продолжаем перевод комикса с языка «$source» на «$target»; начинали его в другом чате. Держись имён, терминов и обращений ниже и тона уже переведённых реплик.';
  }

  @override
  String get chatContinueGlossary => 'Имена и термины (оригинал --> перевод):';

  @override
  String get chatContinueLines =>
      'Последние переведённые реплики ([страница] оригинал --> перевод):';

  @override
  String get chatContinueSummary => 'Что было до этого (сводка старого чата):';

  @override
  String get chatContinueEnd => 'Ответь только «Готово» и жди страниц.';

  @override
  String get chatContinueSummaryRequest =>
      'Мы продолжим этот перевод в новом чате. Напиши для него короткую сводку: персонажи и как они обращаются друг к другу (на «ты» или на «вы», прозвища), имена и термины, о которых мы договорились, и что произошло в последних сценах. Не больше 15 строк.';

  @override
  String get offlineCheckTarget => 'Перевести на';

  @override
  String get offlineCheckAnySource =>
      'С любого языка: нейросеть определит его сама.';

  @override
  String get memoryTightPhone =>
      'Нужно больше, чем свободно сейчас. Что может случиться: телефон закроет другие приложения в фоне и будет заново читать части нейросетей с накопителя — работа пойдёт медленнее. Закройте лишние приложения, включите «Выгружать модели перед следующим шагом» или выберите уровень попроще.';

  @override
  String get memoryShortPhone =>
      'Почти вся память телефона. Что может случиться: работа пойдёт очень медленно, а Android может закрыть программу из-за нехватки памяти. Включите «Выгружать модели перед следующим шагом» или выберите уровень попроще.';

  @override
  String get modelsExport => 'Экспорт моделей…';

  @override
  String get modelsExportTitle => 'Экспорт моделей';

  @override
  String get modelsExportHelp =>
      'Отмеченные модели попадут в один ZIP. На другом компьютере или телефоне «Импорт с диска» поставит их из него без скачивания. Можно хранить и как свою копию — на случай, если модель перестанут раздавать.';

  @override
  String modelsExportTotal(String size) {
    return 'Размер: $size';
  }

  @override
  String modelsExportProgress(int done, int total) {
    return 'Записано файлов: $done из $total';
  }

  @override
  String get modelsExportGo => 'Экспортировать';

  @override
  String modelsExportSaved(String path) {
    return 'Сохранено: $path';
  }

  @override
  String get modelsExportShared =>
      'ZIP готов: выберите в списке «Поделиться», куда его отправить или сохранить («Файлы», Telegram…).';

  @override
  String modelsExportFailed(String error) {
    return 'Не удалось экспортировать: $error';
  }

  @override
  String get readerOpen => 'Читать на весь экран (Esc — назад)';

  @override
  String readerPage(int page, int count) {
    return 'Страница $page из $count';
  }

  @override
  String get modelUncensoredMedium =>
      'Офлайн-перевод «Среднее» без смягчения, 18+ (Qwen3.5-2B abliterated)';

  @override
  String get modelUncensoredHigh =>
      'Офлайн-перевод «Высокое» без смягчения, 18+ (Qwen3.5-9B abliterated)';

  @override
  String get modelUncensoredInfo =>
      'Qwen3.5 с убранными отказами (huihui-ai): мат, оскорбления и грубые сцены переводит с той же силой, что в оригинале, где Index-Translate смягчает. Работает, когда в офлайн-переводчике включено «Без смягчения (18+)». Лицензия Apache-2.0.';

  @override
  String get memoryDetails => 'Память подробно';

  @override
  String get memoryDetailsOpen => 'Память подробно…';

  @override
  String get memoryDetailsHelp =>
      'Выберите, за сколько смотреть, или введите минуты (до суток). Отметки показывают, что происходило: загрузилась или выгрузилась модель, начался или закончился перевод.';

  @override
  String memorySpanMinutes(int n) {
    return '$n мин';
  }

  @override
  String memorySpanHours(int n) {
    return '$n ч';
  }

  @override
  String get memorySpanOwn => 'Свой, мин';

  @override
  String get memoryPointHint =>
      'Наведите на график (или коснитесь), чтобы увидеть значения в тот момент.';

  @override
  String memoryPoint(String time, String device, String app) {
    return '$time: устройство занято на $device, программа — $app';
  }

  @override
  String get memoryPeakTitle => 'Пик за этот промежуток';

  @override
  String memoryPeakDevice(String mb, String time) {
    return 'Устройство: $mb в $time';
  }

  @override
  String memoryPeakApp(String mb, String time) {
    return 'Программа: $mb в $time';
  }

  @override
  String get memoryPartsTitle => 'Из чего состоит память сейчас';

  @override
  String memoryPartTotal(String mb) {
    return 'Вся память: $mb';
  }

  @override
  String memoryPartUsed(String mb) {
    return 'Занято на всём устройстве: $mb';
  }

  @override
  String memoryPartApp(String mb) {
    return 'Занято этой программой: $mb';
  }

  @override
  String memoryPartCached(String mb) {
    return 'Файлы в памяти (среди них модели llama.cpp): $mb';
  }

  @override
  String memoryPartSwap(String used, String total) {
    return 'Подкачка / сжатая память: $used из $total';
  }

  @override
  String get memoryPartsHelp =>
      'Файлы в памяти система отдаёт, когда место нужно другой программе, и потом читает их с накопителя заново: поэтому при большой модели «свободной» памяти может оставаться много.';

  @override
  String get memoryMarksTitle => 'Что происходило';

  @override
  String memoryMarkLoaded(String name) {
    return 'загружено: $name';
  }

  @override
  String get memoryMarkUnloaded => 'модели выгружены';

  @override
  String get memoryMarkPressure => 'не хватило памяти: модели выгружены';

  @override
  String get memoryMarkRunStart => 'начало перевода';

  @override
  String get memoryMarkRunEnd => 'конец перевода';

  @override
  String get memoryCopySummary => 'Копировать сводку (для отчёта об ошибке)';

  @override
  String get memorySummaryCopied => 'Сводка скопирована.';

  @override
  String memorySummaryHead(int n) {
    return 'Память за последние $n мин:';
  }

  @override
  String get ownModelsTitle => 'Свои модели (GGUF)';

  @override
  String get ownModelsHelp =>
      'Любая модель llama.cpp в формате GGUF: добавьте файл .gguf через «Импорт с диска…» выше, а потом используйте для офлайн-перевода.';

  @override
  String get ownModelsHowTo => 'Где взять, как собрать свою, настройки';

  @override
  String get ownModelsNone => 'Пока нет.';

  @override
  String get ownModelUse => 'Использовать для перевода';

  @override
  String ownModelUsed(String name) {
    return 'Офлайн-переводчик теперь использует $name.';
  }

  @override
  String ownModelDeleteAsk(String name) {
    return 'Удалить $name с этого устройства?';
  }

  @override
  String get ownModelsRefresh => 'Обновить список';

  @override
  String get screenHistoryErrors => 'Записывать и ошибки';

  @override
  String get screenHistoryErrorsHelp =>
      'Неудачное распознавание тоже попадает в историю — с текстом ошибки, чтобы потом посмотреть.';

  @override
  String get ownModelPick => 'Выберите модель';

  @override
  String get ownModelBrowse => 'Выбрать файл на диске…';

  @override
  String get offlineParamsChanged =>
      'Сохранено. Действует со следующего перевода (нейросеть загрузится заново с новыми настройками).';

  @override
  String get chatOnlyTranslation => 'Только перевод';

  @override
  String get chatOnlyTranslationHelp =>
      'Распознавание и перевод одним сообщением: чат пишет только перевод каждого кусочка, без оригинала перед ним. Ответ короче, токенов меньше; у кусочков остаётся текст, который у них был.';

  @override
  String get keyStatusHowTo =>
      'Сведения о ключе (баланс, лимит): программа умеет спрашивать OpenRouter и DeepSeek. Для другого сервера добавьте свой запрос в «Шаблон запросов» выше: адрес его страницы ключа и какие поля ответа показать.';

  @override
  String modelTimeLeft(String time) {
    return 'осталось $time';
  }

  @override
  String durationHours(String h, String m) {
    return '$h ч $m мин';
  }

  @override
  String durationMinutes(String m) {
    return '$m мин';
  }

  @override
  String durationSeconds(String s) {
    return '$s с';
  }

  @override
  String get modelsShare => 'Перенести в общую папку…';

  @override
  String get modelsShareHelp =>
      'На телефоне модели лежат в собственной папке программы — её не открыть файловым менеджером. «Перенести в общую папку» кладёт их во внутреннюю память, в ComicTranslateScreen/models: видно в любом проводнике и с компьютера по USB, модель можно удалить или скопировать вручную. Нужен «Доступ ко всем файлам».';

  @override
  String modelsShareAsk(String path, String size) {
    return 'Модели ($size) переедут в $path. Следующий экран попросит «Доступ ко всем файлам» — без него программа не прочитает модели оттуда. Перенос займёт какое-то время.';
  }

  @override
  String get modelsBackToApp => 'Вернуть в программу';

  @override
  String modelsBackAsk(String size) {
    return 'Модели ($size) вернутся в собственную папку программы (в проводнике её не видно).';
  }

  @override
  String get modelsMove => 'Перенести';

  @override
  String get modelsShareAccess =>
      'Включите «Доступ ко всем файлам» для Comic Translate Screen на открывшейся странице, вернитесь и нажмите «Готово».';

  @override
  String get ready => 'Готово';

  @override
  String get modelsShareNoAccess =>
      'Доступа ко всем файлам нет — модели остались на месте.';

  @override
  String modelsMoving(String done, String total) {
    return 'Перенесено файлов: $done из $total';
  }

  @override
  String modelsShareDone(String path) {
    return 'Модели теперь в $path.';
  }

  @override
  String get modelsBackDone => 'Модели снова в папке программы.';

  @override
  String modelsMoveFailed(String error) {
    return 'Не удалось перенести модели: $error';
  }

  @override
  String get keyRequestEdit =>
      'Написать свои запросы (список моделей, сведения о ключе)…';

  @override
  String get panelZoom => 'кнопки вида';

  @override
  String get idleUnload => 'Выгружать неиспользуемые модели через';

  @override
  String get idleUnloadNever => 'Никогда';

  @override
  String idleUnloadMinutes(int n) {
    return '$n мин';
  }

  @override
  String idleUnloadDefault(String choice) {
    return '$choice (по умолчанию здесь)';
  }

  @override
  String get idleUnloadHelp =>
      'Модели остаются в памяти между страницами и чтениями экрана, чтобы следующее началось сразу; после стольких минут без работы они выгружаются. Во время перевода — никогда.';

  @override
  String get idleUnloadInfo =>
      'Любая работа (страница, чтение экрана) начинает отсчёт заново. Следующая работа после выгрузки ждёт, пока модели загрузятся снова (несколько секунд, у больших офлайн-моделей дольше). По умолчанию 3 минуты на телефоне и 10 на компьютере. «Никогда»: модели остаются, пока программа не закрыта или не нажата «Выгрузить модели».';

  @override
  String get settingsInterface => 'Интерфейс';

  @override
  String get settingsDiagnostics => 'Диагностика и отчёты об ошибках';

  @override
  String get screenSpendTitle => 'Расход экрана';

  @override
  String screenSpendLine(String requests, String tokens) {
    return 'За сеанс: запросов $requests · токенов $tokens';
  }

  @override
  String screenSpendThinking(String thinking) {
    return 'Из них $thinking ушло на размышления модели: выключите «Размышления модели» в настройках сервера, чтобы их не тратить.';
  }

  @override
  String get screenSpendNone =>
      'С включения экранного переводчика ничего не потрачено.';

  @override
  String get screenSpendOff =>
      'Расход сеанса считается, пока экранный переводчик включён.';

  @override
  String get screenMaxTokens => 'Длина ответа на одно чтение (токенов)';

  @override
  String get screenMaxTokensOff => 'Как в настройках модели';

  @override
  String get screenMaxTokensHelp =>
      'Ограничивает, сколько может стоить одно чтение экрана. Около 2000 хватает на экран текста; думающая модель остановится здесь, а не потратит тысячи. Если переводы обрываются — увеличьте.';

  @override
  String get screenMaxTokensInfo =>
      'Действует на модели по ключу, которые использует экран (модель распознавания и переводчик); если в их собственных настройках предел ниже, остаётся он. Токен — примерно 3–4 буквы английского текста или 2–3 русского. Уже идущие запросы заканчиваются как начались.';

  @override
  String get keyStatusFull => 'Все подробности на весь экран';

  @override
  String keyStatusFullTitle(String host) {
    return 'Сведения о ключе · $host';
  }

  @override
  String get keyStatusRawTitle => 'Ответ сервера целиком (ключ скрыт)';

  @override
  String get keyStatusRawNone => 'Ответ сервера не сохранён.';

  @override
  String get keyStatusCopy => 'Копировать всё';

  @override
  String get keyStatusCopied => 'Сведения о ключе скопированы (без ключа).';

  @override
  String reportThinking(String thinking, String all) {
    return 'Модель потратила на размышления $thinking из $all токенов ответа: они оплачиваются как ответ. Выключите «Размышления модели» в настройках переводчика, чтобы их не тратить.';
  }

  @override
  String get screenKeyStatus => 'Сведения о ключе (баланс)';

  @override
  String get screenKeyStatusHelp =>
      'Спрашивает у сервиса модели экрана о её ключе: баланс, лимит. Ответ остаётся здесь; нажмите ещё раз, чтобы спросить заново.';

  @override
  String get screenKeyButton => 'Кнопка «Сведения о ключе» в меню шарика';

  @override
  String get screenKeyButtonHelp =>
      'Баланс ключа, не открывая настройки. Видна, когда сервис модели экрана умеет его сообщать (OpenRouter, DeepSeek).';

  @override
  String get keepSentPictures => 'Сохранять картинки, отправленные моделям';

  @override
  String get keepSentPicturesHelp =>
      'В истории запросов: ровно то, что получила модель (рамка, лист с пузырями, страница), — чтобы разобраться, почему перевод вышел неправильным. По умолчанию выключено.';

  @override
  String get keepSentPicturesInfo =>
      'Картинки хранятся на этом устройстве такими, какими ушли (обрезанными, уменьшенными, сжатыми), рядом с историей запросов, и удаляются вместе со своими запросами (хранятся последние 100). В отчёт об ошибке не попадают никогда. «Очистить историю» и «Очистить данные…» удаляют и их. При включении модели загружаются заново.';

  @override
  String historyPictures(int count) {
    return 'Отправленные картинки ($count)';
  }

  @override
  String get historyPictureGone => 'Картинка уже не хранится';

  @override
  String get cleanupSentPictures =>
      'Картинки, отправленные моделям (история запросов)';

  @override
  String get pageArrows => 'Стрелки листания на этой панели';

  @override
  String get chatEveryLabel => 'Новый лист каждые';

  @override
  String get chatEveryApply => 'Расставить';

  @override
  String get chatEveryUnit => 'пузырей';

  @override
  String get blockNumbersTip =>
      'Выбрать пузыри номерами, например 1,5-8,10, и нажать Enter.';

  @override
  String blockNumbersWrong(String part, String count) {
    return 'Не понял «$part»: пузырей на странице $count';
  }

  @override
  String get chatZipFiles => 'Файлами';

  @override
  String get chatZipFilesHelp =>
      'Те же файлы без архива — для чата, который не открывает ZIP';

  @override
  String chatFilesCopied(int count) {
    return 'Файлов скопировано: $count. Вставьте их в чат через Ctrl+V.';
  }

  @override
  String get readerThumbnails => 'Все страницы';

  @override
  String get readerMode => 'Как листать';

  @override
  String get readerModePages => 'Слева направо';

  @override
  String get readerModeRtl => 'Справа налево (манга)';

  @override
  String get readerModeStrip => 'Лентой сверху вниз (манхва)';

  @override
  String get screenCutOff =>
      'ответ оборвался на пределе длины: увеличьте «Длина ответа на одно чтение» в настройках экрана или читайте область поменьше. Думающие модели тратят эту длину ещё и на размышления.';

  @override
  String shelfShort(String count) {
    return 'Полка ($count)';
  }

  @override
  String get navigatorShort => 'Мини-вид';

  @override
  String get readerShort => 'Читать';

  @override
  String get levelBiggerThanDevice => 'больше памяти устройства';

  @override
  String get settingsHistory => 'История';

  @override
  String get historyRequestsTitle => 'Запросы к переводчикам и моделям';

  @override
  String historyRequestsCount(String count) {
    return 'Запросов в истории: $count';
  }

  @override
  String historyPicturesKept(String count, String size) {
    return 'Сохранённых картинок: $count, $size';
  }

  @override
  String get historyScreenTitle => 'Экранный переводчик';

  @override
  String get historyScreenHelp =>
      'Что экранный переводчик прочитал и перевёл (с поиском) — на стороне «Экран» в настройках.';

  @override
  String get historyScreenOpen => 'История экрана';

  @override
  String get historyLinkHelp =>
      'Запросы, сохранённые картинки и их очистка — в разделе «История».';

  @override
  String get readLevelNoVl =>
      'PaddleOCR-VL не скачана. На «Высоком» могут работать модели «Среднего». На «Ультра» сработает базовая модель.';

  @override
  String get readLevelGetVl => 'Скачать в «Моделях»';

  @override
  String get readLevelNoVlHere =>
      'PaddleOCR-VL недоступна на этом устройстве. На «Высоком» могут работать модели «Среднего». На «Ультра» сработает базовая модель.';

  @override
  String memoryNeedLearned(String mb, String estimate) {
    return 'Нужно памяти: $mb — столько занял прошлый прогон с этими моделями (расчёт: $estimate)';
  }

  @override
  String get chatAutoTerms =>
      'Добавлять сами при «Применить» (следующие части их получат)';

  @override
  String get chatSite => 'Чат';

  @override
  String get chatSiteNone => 'Не указан';

  @override
  String get chatMaxPictures => 'Картинок за раз';

  @override
  String chatTooManyPictures(int count, int max) {
    return 'В запросе картинок: $count, а чат берёт за раз $max: отправьте частями («Страниц за раз») или на листах крупнее.';
  }

  @override
  String chatNoZip(String chat) {
    return '$chat не принимает ZIP: отправляйте картинки и текст файлами.';
  }

  @override
  String get chatProfilesTitle => 'Чаты';

  @override
  String get chatProfilesHelp =>
      'Сколько картинок каждый чат берёт в одном сообщении и принимает ли ZIP: окно предупредит, если в запросе больше. Готовые числа — бесплатные тарифы, как известно на 2025–2026 годы; сайты их меняют, поправьте здесь.';

  @override
  String get chatProfileName => 'Название';

  @override
  String get chatProfileNoCheck => '0 — не проверять';

  @override
  String get chatProfileZip => 'Принимает ZIP';

  @override
  String get chatProfileDelete => 'Удалить';

  @override
  String get chatProfileAdd => 'Добавить чат';

  @override
  String get chatProfilesReady => 'Вернуть готовые';

  @override
  String chatProfileLabel(String name, int count) {
    return '$name (до $count картинок)';
  }

  @override
  String get proofreadMenu => 'Вычитка перевода чатом…';

  @override
  String get proofreadTitle => 'Вычитка перевода чатом';

  @override
  String get proofreadHelp =>
      'Скопируйте инструкцию в другой чат: он получит оригиналы и перевод и ответит только исправлениями по меткам. Вставьте ответ сюда и примите те исправления, с которыми согласны, по одному. Идут выбранные страницы (все, если выбрано меньше двух).';

  @override
  String get proofreadNothing =>
      'На этих страницах пока нет переведённых пузырей.';

  @override
  String proofreadLines(int count) {
    return 'Реплик: $count';
  }

  @override
  String get proofreadCopied => 'Скопировано: вставьте в чат.';

  @override
  String get proofreadAnswer => 'Ответ чата';

  @override
  String proofreadFound(int count) {
    return 'Исправлений: $count';
  }

  @override
  String proofreadWas(String text) {
    return 'Было: $text';
  }

  @override
  String proofreadApply(int count) {
    return 'Принять ($count)';
  }

  @override
  String proofreadApplied(int count) {
    return 'Принято исправлений: $count';
  }

  @override
  String get needsArchiveToolPhone =>
      'настоящий архив RAR или 7z на телефоне не открывается: распакуйте его в папку любым приложением-архиватором и добавьте картинки или упакуйте их в ZIP (CBZ)';

  @override
  String get recentProjectsMenu => 'Проекты…';

  @override
  String get projectsWindowTitle => 'Проекты';

  @override
  String get projectsOpenOther => 'Открыть другой проект…';

  @override
  String get projectsFind => 'Найти по названию или папке (Ctrl+F)';

  @override
  String get projectsNothingFound => 'Нет подходящих проектов';

  @override
  String projectsAll(int count) {
    return 'Все недавние проекты ($count)';
  }

  @override
  String projectPages(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count страницы',
      many: '$count страниц',
      few: '$count страницы',
      one: '$count страница',
    );
    return '$_temp0';
  }

  @override
  String get dataFolderHint =>
      'Всё, что программа скачивает и хранит, лежит в её папке. Часть этого (проекты, модели…) можно хранить в своей папке, чтобы смотреть и управлять через файловый менеджер.';

  @override
  String get dataFolderChange => 'Сменить…';

  @override
  String get dataFolderBack => 'Вернуть стандартную';

  @override
  String dataFolderChosen(String path) {
    return 'Ваша папка. Стандартная: $path';
  }

  @override
  String get dataFolderMoveTitle => 'Перенести данные программы?';

  @override
  String dataFolderMoveBody(String size, String to, String from) {
    return 'В «$to» будет скопировано $size. Затем программа перезапустится и будет работать из этой папки, а прежняя ($from) очистится. Ключи API останутся.';
  }

  @override
  String dataFolderUseBody(String to, String from) {
    return 'В «$to» уже есть данные программы (настройки): программа перезапустится и возьмёт их. Текущие данные останутся в «$from».';
  }

  @override
  String get dataFolderMoveButton => 'Перенести и перезапустить';

  @override
  String get dataFolderUseButton => 'Перезапустить с ней';

  @override
  String dataFolderMoving(String done, String total) {
    return 'Копирование: $done из $total';
  }

  @override
  String get dataFolderSame => 'Это и есть текущая папка.';

  @override
  String get dataFolderNested =>
      'Одна папка не может лежать внутри другой — выберите другую.';

  @override
  String get dataFolderNotWritable => 'В эту папку нельзя записывать.';

  @override
  String dataFolderMoveFailed(String error) {
    return 'Не удалось перенести: $error. Всё осталось как было.';
  }

  @override
  String get projectsShowAll => 'Все проекты';

  @override
  String get projectsEmpty =>
      'Проектов пока нет. Откройте страницы и сохраните работу (Ctrl+S): проект появится здесь.';

  @override
  String get projectsOrder => 'Сортировка';

  @override
  String get projectsOrderRecent => 'Дата открытия';

  @override
  String get projectsOrderModified => 'Дата изменения';

  @override
  String get projectsOrderName => 'Имя';

  @override
  String get projectsOrderSize => 'Размер';

  @override
  String get projectsViewGrid => 'Плитки';

  @override
  String get projectsViewList => 'Список';

  @override
  String get projectsFolder => 'Папка проектов';

  @override
  String projectsForgetMissing(int count) {
    return 'Убрать ненайденные ($count)';
  }

  @override
  String projectsShown(int shown, int count) {
    return '$shown из $count';
  }

  @override
  String get projectOpenNow => 'Открыт сейчас';

  @override
  String get projectNotRecent => 'В папке проектов';

  @override
  String get projectRename => 'Переименовать…';

  @override
  String get projectRenameTitle => 'Имя проекта';

  @override
  String get projectNameTaken => 'Проект с таким именем уже есть';

  @override
  String get projectNameEmpty => 'Введите имя';

  @override
  String get projectDuplicate => 'Создать копию';

  @override
  String projectCopied(String name) {
    return 'Создана копия: $name';
  }

  @override
  String get projectDelete => 'Удалить…';

  @override
  String projectDeleteTitle(String name) {
    return 'Удалить проект «$name»?';
  }

  @override
  String get projectDeleteBin =>
      'Файл уйдёт в Корзину, оттуда его можно вернуть.';

  @override
  String get projectDeleteForever =>
      'Файл будет удалён навсегда, вернуть его не получится.';

  @override
  String projectDeleted(String name) {
    return 'Проект удалён: $name';
  }

  @override
  String projectActionFailed(String error) {
    return 'Не получилось: $error';
  }

  @override
  String get projectBusyHint =>
      'Сначала закройте этот проект (откройте другой или начните новую работу)';

  @override
  String get projectMenu => 'Действия с проектом';

  @override
  String get dataFolderHintAndroid =>
      'Перенесите данные в общую память телефона (папка ComicTranslateScreen): их будет видно в файловом менеджере, и они останутся после удаления программы. История и чаты станут видны приложениям, у которых тоже есть «Доступ ко всем файлам»; ключи API остаются в защищённом хранилище телефона.';

  @override
  String get dataFolderToShared => 'Перенести в общую память';

  @override
  String get dataFolderToApp => 'Вернуть в память программы';

  @override
  String get dataFolderNeedsAccess =>
      'Для этого программе нужен «Доступ ко всем файлам». Откроется системная настройка: включите доступ, вернитесь и нажмите кнопку ещё раз.';

  @override
  String get dataFolderGiveAccess => 'Дать доступ';

  @override
  String dataFolderUnreachable(String path) {
    return 'Нет доступа к папке $path: пока программа работает со стандартной папкой. Дайте «Доступ ко всем файлам» и перезапустите программу.';
  }

  @override
  String get dataFolderRestart => 'Перезапустить';

  @override
  String dataFolderOwnAndroid(String path) {
    return 'Общая память. Память программы: $path';
  }

  @override
  String uninstallChosenStays(String path) {
    return 'Папка $path останется: удалите её в файловом менеджере, если она больше не нужна.';
  }

  @override
  String get projectsTabRecent => 'Недавние';

  @override
  String get projectsTabFolders => 'Папки';

  @override
  String get projectsTabAll => 'Все';

  @override
  String get projectsPinned => 'Закреплённые';

  @override
  String get projectsRecentOpened => 'Недавно открытые';

  @override
  String get projectPin => 'Закрепить';

  @override
  String get projectUnpin => 'Открепить';

  @override
  String get projectMove => 'Переместить в папку…';

  @override
  String get projectMoveTitle => 'Переместить в папку';

  @override
  String get projectMoveButton => 'Переместить';

  @override
  String projectMoved(String folder) {
    return 'Перемещено в «$folder»';
  }

  @override
  String get folderHere => 'Сейчас здесь';

  @override
  String get folderNew => 'Новая папка…';

  @override
  String get folderNewTitle => 'Новая папка';

  @override
  String get folderRenameTitle => 'Имя папки';

  @override
  String folderDeleteTitle(String name) {
    return 'Удалить папку «$name»?';
  }

  @override
  String folderDeleteBody(int count) {
    return 'Проектов в ней, вместе с вложенными папками: $count. Они удалятся вместе с папкой.';
  }

  @override
  String get folderHasOpenProject =>
      'В этой папке открытый сейчас проект: сначала закройте его (откройте другой или начните новую работу).';

  @override
  String folderProjects(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count проекта',
      many: '$count проектов',
      few: '$count проекта',
      one: '$count проект',
      zero: 'нет проектов',
    );
    return '$_temp0';
  }

  @override
  String get folderHasFolders => 'есть папки';

  @override
  String get folderEmpty =>
      'Здесь пока пусто. Переместите сюда проект через его меню («Переместить в папку…») или перетащите его на папку.';

  @override
  String get folderUp => 'На папку выше';

  @override
  String get folderMenu => 'Действия с папкой';

  @override
  String get projectSaveFolder => 'Папка';

  @override
  String get dataFolderProgram => 'Папка программы';

  @override
  String get dataFolderMine => 'Своя папка';

  @override
  String get dataFolderChoose => 'Выбрать, что хранить в своей папке…';

  @override
  String get dataGroupsTitle => 'Что хранить в своей папке';

  @override
  String get dataGroupsPick => 'Выбрать папку…';

  @override
  String get dataGroupsHint =>
      'Отмеченное хранится в своей папке и останется там, даже если удалить программу. Остальное работает в папке программы и удаляется вместе с ней.';

  @override
  String get dataGroupProjects => 'Проекты';

  @override
  String get dataGroupProjectsHelp => 'Сохранённые проекты вместе с папками';

  @override
  String get dataGroupModels => 'Модели';

  @override
  String get dataGroupModelsHelp => 'Скачанные нейросети: самое тяжёлое';

  @override
  String get dataGroupUserFiles => 'Свои файлы';

  @override
  String get dataGroupUserFilesHelp =>
      'Добавленные шрифты, языки программы, шаблоны настроек, значок';

  @override
  String get dataGroupHistory => 'История и чаты';

  @override
  String get dataGroupHistoryHelp =>
      'История переводов, чаты, обмен с чатом, учёт расходов';

  @override
  String get dataGroupSettings => 'Настройки';

  @override
  String get dataGroupSettingsHelp =>
      'Все настройки программы (ключи API хранятся отдельно, в защищённом хранилище)';

  @override
  String get dataGroupService => 'Служебное';

  @override
  String get dataGroupServiceHelp =>
      'Журналы, кэш, копии для восстановления после сбоя';

  @override
  String dataGroupModelsApart(String path) {
    return 'Модели уже лежат в отдельной папке: $path';
  }

  @override
  String get dataGroupExisting =>
      'В своей папке это уже есть: оно останется, новое добавится рядом';

  @override
  String dataGroupsCopy(String size) {
    return 'Будет скопировано: $size. Затем программа перезапустится, а старые копии удалятся.';
  }

  @override
  String get dataGroupsNothing => 'Ничего не меняется';

  @override
  String get dataGroupsHistoryAndroid =>
      'История и чаты станут видны приложениям, у которых тоже есть «Доступ ко всем файлам». Ключи API туда не попадут.';

  @override
  String get dataGroupsApply => 'Перенести и перезапустить';

  @override
  String get dataGroupsNoFolder => 'Сначала выберите папку';

  @override
  String dataFolderUnreachableDesktop(String path) {
    return 'Папка $path недоступна (отключён диск?): пока данные берутся из папки программы.';
  }

  @override
  String get projectSaveTitle => 'Сохранить проект';

  @override
  String projectDefaultName(String date) {
    return 'Проект $date';
  }

  @override
  String get dataFolderPlainOnly =>
      'Выберите обычную папку в памяти телефона или на карте памяти (не облако и не подборку)';

  @override
  String get projectsAscending => 'По возрастанию';

  @override
  String get projectsDescending => 'По убыванию';

  @override
  String get dataWhereTitle => 'Что где хранится';

  @override
  String get dataWhereApart => 'Папка моделей';

  @override
  String get settingsStorage => 'Хранилище';

  @override
  String get storageLink => 'Где хранятся данные: Хранилище';

  @override
  String get storageHint =>
      'Где программа хранит данные и сколько места они занимают. Каждую группу можно держать в своей папке: там она останется, даже если удалить программу. Остальное лежит в папке программы и удаляется вместе с ней. Перенос безопасен: если программу закроют или устройство выключится посреди переноса, данные останутся на старом месте.';

  @override
  String get storageSpace => 'Место';

  @override
  String storageUsed(String size) {
    return 'Программа занимает: $size';
  }

  @override
  String storageFree(String size) {
    return 'Свободно на диске: $size';
  }

  @override
  String get storageAccessYes =>
      '«Доступ ко всем файлам»: есть (нужен для своих папок в общей памяти)';

  @override
  String get storageAccessNo =>
      '«Доступ ко всем файлам»: нет. Он нужен, чтобы хранить данные в своих папках общей памяти.';

  @override
  String storageGroupIn(String path) {
    return 'Своя папка: $path';
  }

  @override
  String get storageGroupHome => 'В папке программы';

  @override
  String storageGroupModelsApart(String path) {
    return 'Папка моделей (Настройки → Модели): $path';
  }

  @override
  String storageUnreachable(String path) {
    return 'Папка $path недоступна: пока данные берутся из папки программы.';
  }

  @override
  String get storageMove => 'Переместить в папку…';

  @override
  String get storageMoveHome => 'В папку программы';

  @override
  String get storageOpen => 'Открыть папку';

  @override
  String get storageClear => 'Очистить…';

  @override
  String get storageGroupMenu => 'Действия с группой';

  @override
  String get storageGoModels => 'Перейти к моделям';

  @override
  String storageSelected(int count) {
    return 'Отмечено: $count';
  }

  @override
  String get storageMoveSelected => 'Переместить отмеченные…';

  @override
  String get storageHomeSelected => 'Отмеченные — в папку программы';

  @override
  String get storageAllHome => 'Вернуть всё в папку программы';

  @override
  String get storageMoreCleanup => 'Подробная очистка…';

  @override
  String get storageFolders => 'Папки';

  @override
  String storageFolderHolds(String groups) {
    return 'Здесь: $groups';
  }

  @override
  String storageWhereTitle(String groups) {
    return 'Куда переместить: $groups';
  }

  @override
  String get storageUsedFolders => 'Уже выбранные папки';

  @override
  String get storageOtherFolder => 'Другая папка…';

  @override
  String storageNoRoom(String need, String free, String folder) {
    return 'Не хватит места в «$folder»: нужно $need, свободно $free.';
  }

  @override
  String get storageConfirmSafe =>
      'Потом программа перезапустится. Если её закроют или устройство выключится посреди переноса, данные останутся на старом месте, а недоделанные копии удалятся при следующем запуске.';

  @override
  String storageClearTitle(String group) {
    return 'Очистить «$group»?';
  }

  @override
  String storageClearSize(String size) {
    return 'Будет удалено: $size. Отменить это нельзя.';
  }

  @override
  String get storageClearService =>
      'Журналы, прогоны, отчёты и кэш. Копия для восстановления после сбоя и открытые сейчас страницы останутся.';

  @override
  String get storageClearHistory =>
      'История переводов, чаты, обмен с чатом и учёт расходов.';

  @override
  String get storageClearUserFiles =>
      'Добавленные шрифты, свои языки программы, шаблоны настроек и свой значок.';

  @override
  String storageClearType(String word) {
    return 'Чтобы удалить все проекты, введите слово $word';
  }

  @override
  String storageCleared(String size) {
    return 'Освобождено: $size';
  }

  @override
  String get storageNothing => 'Здесь нечего удалять';

  @override
  String get dataFolderInsideData =>
      'Эта папка внутри данных программы (например, папки проектов): выберите другую.';
}
