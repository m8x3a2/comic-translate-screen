// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get chatContinueReply => 'Continue from the interruption';

  @override
  String get chatContinuePrompt =>
      'Continue from where the reply was interrupted without repeating the text already received.';

  @override
  String get chatContinueHelp =>
      'Paste this into the new chat first, then send the pages as usual. You can edit it here.';

  @override
  String get chatResendAttachments => 'Resend attachments from chat history';

  @override
  String get chatResendAttachmentsNotice =>
      'This request also includes attachments from earlier messages.';

  @override
  String get trErrInterrupted =>
      'the response stream closed without a completion signal';

  @override
  String get chatIncompleteResponse => 'Incomplete response';

  @override
  String get translatorStream => 'Stream response (SSE)';

  @override
  String get translatorStreamHelp =>
      'The test chat shows text as it arrives if the server supports OpenAI Chat Completions streaming.';

  @override
  String get translatorStreamTemplateHelp =>
      'Configure streaming in the template when a full Chat and translation HTTP request is active.';

  @override
  String get httpEditorFormatsHelp =>
      'For SSE chat responses, set format to sse and text to the path of a text chunk. For multipart, use Content-Type: multipart/form-data and put files in the file field of the JSON body.';

  @override
  String get httpEditorCheckResponse => 'Check pasted SSE';

  @override
  String get httpEditorSampleSse =>
      'Paste the SSE events, including blank lines';

  @override
  String get httpEditorAttachFile => 'Attach file';

  @override
  String get httpEditorRemoveFile => 'Remove file';

  @override
  String get httpEditorFileTooLarge => 'The file exceeds 10 MB.';

  @override
  String get httpEditorFileNeedsTemplate =>
      'An attachment requires a multipart template with a file field set to files.';

  @override
  String httpEditorFileConfirm(String name) {
    return 'The test sends the file $name.';
  }

  @override
  String get translatorTestFileConfirm => 'Send attachments?';

  @override
  String translatorTestFileNetwork(String destination) {
    return 'The attachments and conversation will be sent to $destination.';
  }

  @override
  String get modelPromptPreset => 'Prompt preset';

  @override
  String get modelPromptPresetStandard => 'Built-in prompt';

  @override
  String get modelPromptPresetAdd => 'Create preset';

  @override
  String get modelPromptPresetEdit => 'Edit preset';

  @override
  String get modelPromptPresetNameRequired => 'Enter a name.';

  @override
  String get modelPromptPresetNameTaken => 'This name is already used.';

  @override
  String get modelPromptPresetTextRequired => 'Enter the instructions.';

  @override
  String get modelPromptPresetHelp =>
      'Selecting a preset copies its text into the editor. Save to apply the text and keep changes to the preset list.';

  @override
  String get ownServerAiGuide => 'Setup prompt for an AI assistant';

  @override
  String get ownServerAiGuideCopy => 'Copy the full prompt';

  @override
  String get chatsWorkspace => 'Chats';

  @override
  String get chatUntitled => 'Untitled chat';

  @override
  String get chatEmpty => 'Write a message or attach an image.';

  @override
  String get chatNew => 'New chat';

  @override
  String get chatNewFolder => 'New folder';

  @override
  String get chatThreadTitle => 'Chat title';

  @override
  String get chatConnection => 'Connection';

  @override
  String get chatCreate => 'Create';

  @override
  String get chatFolderName => 'Folder name';

  @override
  String get chatPasswordHelp =>
      'Chats and images in this folder will be encrypted. Keep the password. It cannot be recovered.';

  @override
  String get chatPassword => 'Password';

  @override
  String get chatRepeatPassword => 'Repeat password';

  @override
  String get chatPasswordMismatch => 'Passwords differ';

  @override
  String get chatRequired => 'Enter a value';

  @override
  String get chatUnlock => 'Unlock folder';

  @override
  String get chatLock => 'Lock folder now';

  @override
  String get chatProtect => 'Set folder password';

  @override
  String get chatUnlockError =>
      'Could not unlock the folder. Check the password.';

  @override
  String get chatStorageError =>
      'Could not read or save the chat library. Check the folder and close any other instance using it.';

  @override
  String get chatStorageSettings => 'Chat storage settings';

  @override
  String get chatStorageHelp =>
      'Choose where to keep the chat library. Changing the location opens the library in the selected folder. The previous library stays in its folder.';

  @override
  String get chatChooseLocation => 'Choose folder';

  @override
  String get chatRelock => 'Ask for the folder password again';

  @override
  String get chatRelockRestart => 'After restarting the app';

  @override
  String get chatRelock30 => '30 minutes after unlocking';

  @override
  String get chatRelock60 => '60 minutes after unlocking';

  @override
  String get chatRename => 'Rename';

  @override
  String get chatPin => 'Pin chat';

  @override
  String get chatUnpin => 'Unpin chat';

  @override
  String get chatMove => 'Move to folder';

  @override
  String get chatMovePrivacy =>
      'After moving, the chat uses the protection settings of its destination.';

  @override
  String get chatDelete => 'Delete chat';

  @override
  String get chatDeleteFolder => 'Delete folder';

  @override
  String chatDeleteFolderWarning(String folder) {
    return 'Delete “$folder” and all the chats inside? This cannot be undone.';
  }

  @override
  String get chatNoFolder => 'Outside folders';

  @override
  String get chatUnlockToMove =>
      'Unlock a protected folder before moving a chat into it.';

  @override
  String get chatAll => 'All chats';

  @override
  String get chatChoose => 'Choose or create a chat';

  @override
  String get chatTitleSearch => 'Search chat titles';

  @override
  String get chatMessageSearch => 'Search messages in this chat';

  @override
  String get chatNoMessagesFound => 'No matching messages';

  @override
  String get chatConnectionMissing => 'The chat\'s connection is unavailable.';

  @override
  String get chatOwnServerOriginal => 'Own server · Original connection';

  @override
  String chatOwnServerNamed(String name) {
    return 'Own server · $name';
  }

  @override
  String get httpEditorOffline => 'Check pasted JSON';

  @override
  String get httpEditorStatus => 'HTTP status of the sample';

  @override
  String get httpEditorStatusError => 'Enter a status code from 100 to 599.';

  @override
  String get httpEditorSampleJson => 'Paste the response JSON';

  @override
  String get checkSample => 'Check sample';

  @override
  String get fillPromptSample => 'Use sample';

  @override
  String get requestTemplateImport => 'Import JSON';

  @override
  String get requestTemplateExport => 'Export JSON';

  @override
  String get requestTemplateImported => 'Template imported and selected.';

  @override
  String get requestTemplateTransferError =>
      'Could not transfer the template. Check the JSON format, paths and credentials.';

  @override
  String get openRouterTemplateHelp =>
      'Applies to OpenRouter translation, test chat and network OCR. Select “Profile settings” to restore the built-in requests.';

  @override
  String get modelPromptEditor => 'Prompt editor';

  @override
  String get modelPromptInstructions => 'Custom instructions';

  @override
  String get modelPromptHelp =>
      'These instructions are added to the built-in prompt. Leave them empty to use the built-in prompt alone. Keep the response format so the app can match the text to its frames.';

  @override
  String get modelPromptExample => 'Expected response for two sample frames';

  @override
  String get modelPromptReply => 'Paste a reply to check its format locally';

  @override
  String get modelPromptValid => 'Both sample frames matched.';

  @override
  String get modelPromptInvalidJson => 'The reply contains malformed JSON.';

  @override
  String modelPromptMissing(String frames) {
    return 'Missing or unusable response for $frames.';
  }

  @override
  String get modelViaChat => 'External chat';

  @override
  String get modelNotSelected => 'model not selected';

  @override
  String modelForOcr(String model) {
    return 'OCR · $model';
  }

  @override
  String modelForTranslation(String model) {
    return 'Translation · $model';
  }

  @override
  String modelForCombined(String model) {
    return 'OCR · $model (with translation)';
  }

  @override
  String get translationReview => 'Review translation';

  @override
  String get translationReviewScope => 'Pages without a chapter';

  @override
  String get translationReviewEmpty => 'No flagged omissions';

  @override
  String get translationReviewNext => 'Next';

  @override
  String get translationReviewRetry => 'Translate omissions';

  @override
  String get ownServerProfile => 'Server profile';

  @override
  String get requestTemplate => 'Request template';

  @override
  String get httpEditorChat => 'Chat and translation';

  @override
  String get httpEditorModels => 'Model list';

  @override
  String get httpEditorOperations => 'Full HTTP requests';

  @override
  String get httpEditorLegacy => 'Compatibility settings';

  @override
  String get httpEditorBalance => 'Balance';

  @override
  String get httpEditorRequest => 'HTTP request';

  @override
  String get httpEditorResponse => 'Response rules (JSON)';

  @override
  String get httpEditorSampleLabel => 'Test message';

  @override
  String get httpEditorSampleMessage => 'Reply with OK.';

  @override
  String get httpEditorHelp =>
      'The path is relative to the profile’s base address. Leave a blank line between headers and the JSON body. Use the variables shown in the example to insert the active key or chat data.';

  @override
  String get httpEditorTips =>
      'By default, HTTP 2xx is accepted. Set statuses to a list of specific codes. On 401, check the authorization header. On 404, check the path. If HTTP succeeds but extraction fails, compare the response rules to the returned JSON.';

  @override
  String get httpEditorPreview => 'Preview';

  @override
  String get httpEditorSend => 'Send test';

  @override
  String httpEditorConfirm(String request) {
    return 'Send $request using this profile? The test sends a real request and may use tokens or change data on the server.';
  }

  @override
  String get httpEditorExtracted => 'Extracted result';

  @override
  String get httpEditorResult => 'HTTP test result';

  @override
  String get httpEditorCopy => 'Copy report';

  @override
  String get httpEditorApply => 'Use this request';

  @override
  String get requestTemplateNone => 'Profile settings';

  @override
  String get requestTemplateHelp =>
      'Blank template fields use the profile settings. Edits apply to every connection using this template.';

  @override
  String get requestTemplateAdd => 'Create request template';

  @override
  String get requestTemplateEdit => 'Edit request template';

  @override
  String get requestTemplateDelete => 'Delete request template';

  @override
  String requestTemplateDeleteHelp(String name) {
    return 'Delete “$name”? Connections using it will return to their own request settings.';
  }

  @override
  String get requestTemplateEditorHelp =>
      'A template can be shared by several profiles. Enter the address, model and API key in each profile. Blank fields inherit profile settings. The grey examples are hints.';

  @override
  String get requestTemplateName => 'Template name';

  @override
  String get requestTemplateNameRequired => 'Enter a template name.';

  @override
  String get requestTemplateNameTaken =>
      'A template with this name already exists.';

  @override
  String get requestTemplateChatPath => 'Chat path';

  @override
  String get requestTemplateModelsPath => 'Model list path';

  @override
  String get requestTemplateOptions => 'Additional chat fields (JSON)';

  @override
  String get requestTemplateStatusPath => 'Key details path';

  @override
  String get requestTemplateStatusPathHelp =>
      'Optional GET request. The program uses the selected profile’s API key.';

  @override
  String get requestTemplateStatusFields =>
      'Key details response fields (JSON)';

  @override
  String get requestTemplatePathError =>
      'Enter paths relative to the profile’s API address, without a host or query parameters.';

  @override
  String get requestTemplateOptionsError =>
      'Enter a JSON object without model, messages or stream.';

  @override
  String get requestTemplateCredentialsError =>
      'Keep authorization fields and API keys in the profile’s API key field.';

  @override
  String get requestTemplateStatusError =>
      'For key details, provide both a path and a JSON object that maps display labels to response fields.';

  @override
  String requestTemplateStatusConsent(String host) {
    return 'Send the saved API key to $host to request its details.';
  }

  @override
  String get ownServerOriginal => 'Original connection';

  @override
  String get ownServerKeyActive => 'Active API key';

  @override
  String get ownServerKeyFirst => 'First key';

  @override
  String ownServerKeyNumber(int number) {
    return 'Key $number';
  }

  @override
  String get ownServerKeyNone => 'Without a key';

  @override
  String get ownServerKeyAdd => 'Add API key';

  @override
  String get ownServerKeyEditNote => 'Edit key note';

  @override
  String get ownServerKeyValue => 'New API key';

  @override
  String get ownServerKeyNote => 'Key note';

  @override
  String get ownServerKeyNoteHelp =>
      'Optional. A label to help identify this key.';

  @override
  String get ownServerKeyRequired => 'Enter an API key.';

  @override
  String get ownServerKeyNoteSecret =>
      'Enter the key in the API key field. Use the note to describe it.';

  @override
  String get ownServerKeySaveFailed => 'Could not save the key or note.';

  @override
  String get ownServerKeyRemoveBody =>
      'The selected key and its note will be removed from this app. You can choose another saved key manually.';

  @override
  String get ownServerKeysSecureHelp =>
      'Key values are stored in Windows secure storage. Requests use the key selected below.';

  @override
  String get ownServerLoadModels => 'Load models';

  @override
  String get ownServerModelsNeedUrl =>
      'Enter a valid API base URL and relative models path in the settings.';

  @override
  String ownServerModelsHelp(String host) {
    return 'Load the model list from $host using the saved API key, if present.';
  }

  @override
  String get ownServerSetupGuideTitle => 'How to connect your own server';

  @override
  String get ownServerCopyGuide => 'Copy instructions';

  @override
  String get ownServerGuideCopied => 'Instructions copied';

  @override
  String get ownServerSetupGuide =>
      '1. In Settings → Translator → Own server, add a profile with + and name it.\n2. Enter the base URL from your provider’s documentation. The app appends /chat/completions and /models to it. Include /v1 only if it is part of that base URL. For example, RelayModels documents https://api.relaymodels.com/v1. Use HTTP for localhost or your LAN only if the server calls for it.\n3. Save the API key in the API key field. Local servers can often work without a key. Press Load models to pick a model ID, or type it. Leave Model blank if your server can pick its own default.\n4. Send a short message in Test chat. Open Logs to see the request, HTTP status and response. Review any message text before sharing the logs. Share the service documentation and the redacted report when asking for help. Keep your key in the API key field.\n5. In More settings, you can change the relative endpoint paths and add or omit JSON fields. The expected response uses choices[].message.content for chat and data[].id for the model list.';

  @override
  String get ownServerOcrConnection => 'Server connection for recognition';

  @override
  String get ownServerOcrSearch => 'Search by name or address';

  @override
  String get ownServerOcrManual => 'Separate address (previous settings)';

  @override
  String get ownServerOcrMissing =>
      'Profile deleted. Select another connection.';

  @override
  String get ownServerOcrConnectionHelp =>
      'Profiles are shared with Translator. Choose the recognition connection and vision model here.';

  @override
  String get ownServerOcrSharedSettings => 'Shared connection settings';

  @override
  String get ownServerOcrSharedSettingsHelp =>
      'Changes to the address, active key or template also apply in Translator when it uses this profile.';

  @override
  String get revokeNetworkInfo =>
      'Remove this app’s saved permission for the server. The app will ask again before sending data. The API key stays saved.';

  @override
  String get translatorTestDiagnostics => 'Logs';

  @override
  String get translatorTestDiagnosticsHelp =>
      'Latest attempt in this chat. Authentication headers and image data are hidden. Check the message text before sharing.';

  @override
  String get translatorTestDiagnosticsEmpty =>
      'Send a message to see the request and the server response.';

  @override
  String get translatorTestRequest => 'Request';

  @override
  String get translatorTestResponse => 'Response';

  @override
  String get translatorTestCopyDiagnostics => 'Copy logs';

  @override
  String ownServerModelsDialogHelp(String host) {
    return 'The list comes from $host. The saved key is used if present. Some servers report model IDs only, without capabilities or prices.';
  }

  @override
  String ownServerModelsConsent(String host) {
    return 'Send the saved API key to $host to load its model list?';
  }

  @override
  String get ownServerAdd => 'Add a connection';

  @override
  String get ownServerRename => 'Rename connection';

  @override
  String get ownServerName => 'Connection name';

  @override
  String get ownServerNameTaken =>
      'A connection with this name already exists.';

  @override
  String get ownServerSearch => 'Search by name, address or model';

  @override
  String get ownServerSortAdded => 'By addition order';

  @override
  String get ownServerSortName => 'By name';

  @override
  String get ownServerNoMatches => 'No matching connections';

  @override
  String get ownServerRemoveTitle => 'Delete this connection?';

  @override
  String get ownServerRemoveBody =>
      'The profile, its settings and all its saved keys and notes will be deleted.';

  @override
  String get blockOrderTooltip =>
      'The bubble\'s number in the reading order: click to put it in another place';

  @override
  String blockOrderHere(int n) {
    return '$n: this bubble';
  }

  @override
  String blockOrderPlace(int n, String text) {
    return 'Make it number $n (now there: $text)';
  }

  @override
  String get rememberPages =>
      'Remember earlier pages of the chapter (experimental)';

  @override
  String get rememberPagesOff => 'Off (default)';

  @override
  String get rememberPagesInfo =>
      'An idea of Koharu, one conversation per chapter. With each page the translator gets the source and translation of a few earlier pages of the same chapter (folder or archive), so names, terms and tone stay the same from page to page. For networks: OpenRouter, your own server, offline Medium and up; OPUS-MT (Low) does not use it. Paid translators charge for these lines too, the request is longer; the offline network gets slower. Pages translated in this working session, at most 1500 characters.';

  @override
  String get offlineCheck => 'Try a translation';

  @override
  String get offlineCheckTitle => 'Offline translation check';

  @override
  String get offlineCheckHelp =>
      'Type or paste a phrase to see how the offline translator puts it. Nothing goes to the internet.';

  @override
  String offlineCheckLevel(String level) {
    return 'Level from the settings: $level. For the check you can pick another below; the settings stay as they are.';
  }

  @override
  String offlineAutoNow(String level) {
    return '\"Automatically\" chooses now: $level.';
  }

  @override
  String get offlineCheckEnRu => 'English → Russian';

  @override
  String get offlineCheckRuEn => 'Russian → English';

  @override
  String get offlineCheckPhrase => 'Phrase';

  @override
  String get offlineCheckTranslate => 'Translate';

  @override
  String offlineCheckTime(String seconds) {
    return 'Done in $seconds s (with loading the model).';
  }

  @override
  String offlineCheckNoModel(int megabytes) {
    return 'The model of this direction is not downloaded (about $megabytes MB).';
  }

  @override
  String get offlineCheckDownload => 'Download';

  @override
  String get offlineCheckDownloading => 'Downloading…';

  @override
  String get translatorTestChat => 'Test chat';

  @override
  String get translatorTestHelp =>
      'Send a short message to check the connection. The provider may charge for the request.';

  @override
  String get translatorTestMessage => 'Message';

  @override
  String get translatorTestSend => 'Send';

  @override
  String get translatorTestAttachImage => 'Attach image (Ctrl+V to paste)';

  @override
  String get translatorTestPastedImage => 'Pasted image';

  @override
  String get translatorTestRemoveImage => 'Remove attachment';

  @override
  String get translatorTestImageHint =>
      'Leave the message empty to transcribe the image.';

  @override
  String get translatorTestOcrPrompt =>
      'Transcribe the text in the image exactly as written.';

  @override
  String get translatorTestInvalidImage =>
      'Could not read the image. Use PNG, JPEG or WebP.';

  @override
  String get translatorTestImageTooLarge =>
      'The image exceeds 10 MB or 24 megapixels.';

  @override
  String get translatorTestImageConfirm => 'Send the image?';

  @override
  String translatorTestImageNetwork(String destination) {
    return 'The images and conversation will be sent to $destination.';
  }

  @override
  String translatorTestNetwork(String host, String where) {
    return 'The chat sends the conversation to $host ($where).';
  }

  @override
  String get appTitle => 'Comic Translate Screen';

  @override
  String get homeTagline => 'Translate comics on your own computer';

  @override
  String get openFiles => 'Open files…';

  @override
  String get openFolder => 'Open folder…';

  @override
  String get addPages => 'Add pages';

  @override
  String get dropHint => 'or drag files into this window';

  @override
  String get supportedFormats =>
      'Images (PNG, JPG, WEBP, BMP), comic archives (CBZ, ZIP, EPUB, CBR, CB7, CBT), PDF, Photoshop files (PSD) and projects (.ctsproj)';

  @override
  String get privacyLocal =>
      'Everything runs on this computer; nothing is sent anywhere.';

  @override
  String privacySends(String host) {
    return 'For translation, the text is sent to $host';
  }

  @override
  String get importing => 'Opening files…';

  @override
  String importFailed(String name, String error) {
    return 'Could not open $name: $error';
  }

  @override
  String skippedFiles(String names) {
    return 'Skipped (not images, archives or PDF): $names';
  }

  @override
  String get noPagesFound => 'No pages found in the selected files';

  @override
  String get closeAll => 'Close all pages';

  @override
  String get cancel => 'Cancel';

  @override
  String get close => 'Close';

  @override
  String get ok => 'OK';

  @override
  String get save => 'Save';

  @override
  String get removePage => 'Remove page';

  @override
  String get translateAll => 'Translate all';

  @override
  String get translateAgain => 'Translate again';

  @override
  String get stop => 'Stop';

  @override
  String get stopping => 'Stopping…';

  @override
  String get report => 'Report';

  @override
  String get export => 'Export';

  @override
  String get settings => 'Settings';

  @override
  String get sourceLanguage => 'Source language';

  @override
  String get targetLanguage => 'Target language';

  @override
  String get languageAuto => 'Auto';

  @override
  String get languageAutoHint =>
      'Source language: found by the letters of each bubble (Latin, Cyrillic, Japanese, Korean, Chinese). For English pages, choosing English reads more accurately.';

  @override
  String get languageRecent => 'Recent';

  @override
  String get languagePopular => 'Popular';

  @override
  String get languageAll => 'All languages…';

  @override
  String get languageSearch => 'Find a language';

  @override
  String get languageNoMatch => 'No language found';

  @override
  String get languageNeedsOtherOcr => 'needs another OCR';

  @override
  String get languageNeedsOtherOcrHelp =>
      '“Needs another OCR”: the OCR chosen does not read this script. Under such a language you see which OCR of the program reads it; a model that sees pictures reads any script (“Model by key”, “By hand through a chat AI”). The OCR is chosen in Settings, Recognition.';

  @override
  String languageReadBy(int count, String names) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Read by: $names',
      one: 'Read by: $names',
    );
    return '$_temp0';
  }

  @override
  String get viewOriginal => 'Original';

  @override
  String get viewTranslated => 'Translation';

  @override
  String get viewMask => 'Mask';

  @override
  String get viewMaskHelp =>
      'What will be cleaned: in red over the picture, without the translation. Bright red goes to the network, light red is only filled with plain background. Opens by itself with the brush, the eraser and \"Fit\"';

  @override
  String get maskOnly =>
      'Mask only: white on black, without the picture (small holes and forgotten bits show)';

  @override
  String get showBoxes => 'Text boxes';

  @override
  String get zoomFit => 'Fit to window';

  @override
  String get zoomActual => 'Actual size';

  @override
  String get zoomIn => 'Zoom in';

  @override
  String get zoomOut => 'Zoom out';

  @override
  String get notTranslatedYet => 'This page is not translated yet';

  @override
  String pageEnlarged(String factor) {
    return 'Enlarged ×$factor for sharp text';
  }

  @override
  String get textPanel => 'Text';

  @override
  String get noTextFound => 'No text found on this page';

  @override
  String get translateToSeeText => 'Translate the page to see its text here';

  @override
  String get stageLoading => 'Loading models';

  @override
  String stageDownloading(String percent) {
    return 'Downloading models: $percent%';
  }

  @override
  String get stageDetect => 'Finding text';

  @override
  String get stageOcr => 'Reading text';

  @override
  String get stageTranslate => 'Translating';

  @override
  String get stageClean => 'Removing text';

  @override
  String get stageRender => 'Drawing the translation';

  @override
  String get stageExport => 'Saving';

  @override
  String progressPage(String current, String total) {
    return 'Page $current of $total';
  }

  @override
  String remaining(String time) {
    return 'about $time left';
  }

  @override
  String pagesSummary(String total, String done) {
    return 'Pages: $total, translated: $done';
  }

  @override
  String statusSkipped(String reason) {
    return 'Skipped: $reason';
  }

  @override
  String get statusDone => 'Translated';

  @override
  String get statusRunning => 'In progress';

  @override
  String get reportTitle => 'Translation report';

  @override
  String reportSummary(String done, String total, String time) {
    return 'Translated $done of $total pages in $time';
  }

  @override
  String get reportCancelled => 'Stopped before the end';

  @override
  String get reportsPrivacyNote =>
      'What goes into a bug report: the log (which steps ran, how long they took, the file names of the pages, errors) and the settings. API keys are masked; there are no page pictures. Recognized and translated text is in it only while the test mode is on, plus up to 300 characters of an online translator\'s reply when that reply was broken. Reports stay on this computer and are never sent anywhere by themselves.';

  @override
  String reportTotalPerPage(String time) {
    return 'total $time';
  }

  @override
  String secondsShort(String value) {
    return '$value s';
  }

  @override
  String minutesSeconds(String minutes, String seconds) {
    return '$minutes min $seconds s';
  }

  @override
  String stepDoneDetect(String count) {
    return 'Bubbles found: $count';
  }

  @override
  String stepDoneRecognize(String count) {
    return 'Bubbles read: $count';
  }

  @override
  String stepDoneTranslate(String count) {
    return 'Bubbles translated: $count';
  }

  @override
  String get stepDoneMask => 'Mask ready';

  @override
  String get stepDoneClean => 'Cleaning done';

  @override
  String stepDoneEmpty(String count) {
    return 'without text: $count';
  }

  @override
  String stepDoneTime(String what, String time) {
    return '$what in $time';
  }

  @override
  String stepDonePages(String pages, String time) {
    return '$pages pages, $time per page on average';
  }

  @override
  String get reportStepTimes => 'Time of the steps, per page on average:';

  @override
  String get reportSkipped => 'Skipped pages';

  @override
  String reportExported(String path) {
    return 'Text and cleaned pages were saved to $path';
  }

  @override
  String get reportNoSkipped => 'Every page went through.';

  @override
  String reportStopped(String reason) {
    return 'Translation stopped: $reason. The remaining pages were not sent.';
  }

  @override
  String get handEditedTitle => 'Pages changed by hand';

  @override
  String handEditedBody(String count) {
    return 'Pages to translate that were changed by hand (text, boxes, formatting or cleaning): $count. Translating them again replaces those changes; Ctrl+Z on a page brings them back while the program is open.';
  }

  @override
  String get handEditedTranslate => 'Translate again';

  @override
  String get handEditedSkip => 'Skip them';

  @override
  String emptyFramesTitle(int count) {
    return 'Frames without text: $count';
  }

  @override
  String get emptyFramesBody =>
      'These frames have no recognized text yet. Maybe they were left empty on purpose (a sound, a picture). Recognize them before translating, or translate without them? Empty frames are not sent to the translator.';

  @override
  String get emptyFramesRemember =>
      'Remember my choice (it can be changed in the settings, \"Translator\")';

  @override
  String get emptyFramesRead => 'Recognize them';

  @override
  String get emptyFramesSkip => 'Translate without them';

  @override
  String get emptyFrames => 'Frames without text before translating';

  @override
  String get emptyFramesHelp =>
      'What \"Translate\" does when frames on the page have no text yet.';

  @override
  String get emptyFramesAsk => 'Ask every time';

  @override
  String get emptyFramesAlwaysRead => 'Recognize them';

  @override
  String get emptyFramesAlwaysSkip => 'Translate without them';

  @override
  String get missingAddressTitle => 'Server address needed';

  @override
  String missingAddressBody(String name) {
    return '\"$name\" has no server address. Enter it in Settings → Translator (for example https://openrouter.ai/api/v1, or http://localhost:1234/v1 for LM Studio), or choose another translator.';
  }

  @override
  String get missingKeyTitle => 'API key needed';

  @override
  String missingKeyBody(String name, String host) {
    return '\"$name\" sends text to $host, which needs an API key. Enter it in Settings → Translator (it is stored in Windows secure storage), or choose a local translator.';
  }

  @override
  String get openSettings => 'Open settings';

  @override
  String missingKeyBodyReading(String name, String host) {
    return '\"$name\" sends pictures of the bubbles to $host, which needs an API key. Check the selected connection in Settings → Recognition or save the key in Settings → Translator. You can also choose local recognition.';
  }

  @override
  String get showInFolder => 'Show in folder';

  @override
  String get goToPage => 'Go to page';

  @override
  String reasonModelMissing(String name) {
    return 'model \"$name\" is not downloaded';
  }

  @override
  String get reasonImage => 'the image could not be read';

  @override
  String get reasonWorkerStopped =>
      'page processing stopped unexpectedly (details are in the log; you can create a bug report in Settings)';

  @override
  String withDetails(String text, String details) {
    return '$text (details: $details)';
  }

  @override
  String get trErrConfig =>
      'the connection is not set up: check its address, model and request settings';

  @override
  String get trErrAuth =>
      'the server did not accept the API key; check the key in Settings';

  @override
  String get trErrCredits =>
      'the translator account has run out of money or credits';

  @override
  String get trErrNotFound => 'wrong server address or model name';

  @override
  String get trErrRateLimit =>
      'the server is busy with too many requests and asks to wait; try again later';

  @override
  String get trErrServer => 'the translator\'s server failed; try again later';

  @override
  String get trErrNetwork =>
      'no connection to the translator\'s server; check the internet connection';

  @override
  String get trErrTimeout => 'the translator\'s server did not answer in time';

  @override
  String get trErrBadReply =>
      'the translator answered in a form the program cannot read';

  @override
  String get trErrCutOff =>
      'the answer was cut off: the model ran out of \"Maximum answer length\" (translator settings → \"More settings\"). Raise it or lower \"Pages in one request\"; models that think first spend the length on thinking too';

  @override
  String get trErrOther => 'translation failed';

  @override
  String get needsArchiveTool =>
      'CBR, RAR, CB7 and 7Z need 7-Zip (7-zip.org) or WinRAR installed';

  @override
  String get archivePassword =>
      'the archive is protected by a password: unpack it with 7-Zip or WinRAR and open the folder';

  @override
  String exportFailed(String error) {
    return 'Could not save the pages: $error';
  }

  @override
  String importedAs(String model) {
    return 'installed as $model';
  }

  @override
  String get notAModelFile => 'not a known model file';

  @override
  String get unexpectedError =>
      'Something went wrong. Details are in the log; a bug report helps fix it.';

  @override
  String runFailed(String error) {
    return 'Could not start: $error';
  }

  @override
  String get networkTitle => 'Send text over the network?';

  @override
  String networkBody(String name, String host, String where) {
    return '\"$name\" sends the recognized text to $host ($where).';
  }

  @override
  String get networkWhereLan => 'a computer on your local network';

  @override
  String get networkWhereCloud => 'an internet service';

  @override
  String get networkBodyImage =>
      'Page images are sent too (setting \"Send page image\").';

  @override
  String networkBodyReading(String name, String host, String where) {
    return '\"$name\" sends the pictures of the bubbles to $host ($where) to read their text.';
  }

  @override
  String get networkOffline =>
      'To work fully offline, choose a local translator in Settings.';

  @override
  String get allowOnce => 'Allow this time';

  @override
  String get allowAlways => 'Always allow for this server';

  @override
  String get downloadTitle => 'Download models?';

  @override
  String downloadBody(String size) {
    return 'These models are needed and not downloaded yet ($size in total). They are saved on this computer and then work without internet.';
  }

  @override
  String downloadFrom(String size, String host) {
    return '$size, from $host';
  }

  @override
  String get download => 'Download';

  @override
  String downloadFailed(String error) {
    return 'Download failed: $error';
  }

  @override
  String get exportTitle => 'Choose a folder for the translated pages';

  @override
  String exportDone(String count, String path) {
    return 'Saved $count page(s) to $path';
  }

  @override
  String get nothingToExport => 'No translated pages yet';

  @override
  String get settingsGeneral => 'General';

  @override
  String get settingsTranslator => 'Translator';

  @override
  String get settingsOcr => 'Recognition';

  @override
  String get settingsCleaning => 'Cleaning';

  @override
  String get settingsText => 'Text';

  @override
  String get settingsUpscale => 'Enlarging';

  @override
  String get settingsExport => 'Export';

  @override
  String get settingsModels => 'Models';

  @override
  String get settingsAbout => 'About';

  @override
  String get theme => 'Theme';

  @override
  String get themeSystem => 'As in Windows';

  @override
  String get themeLight => 'Light';

  @override
  String get themeDark => 'Dark';

  @override
  String get uiLanguage => 'Interface language';

  @override
  String get useGpu => 'Use the graphics card (DirectML)';

  @override
  String get useGpuHelp =>
      'Faster on some computers; if something does not work, the processor is used automatically.';

  @override
  String get testMode => 'Test mode';

  @override
  String get testModeHelp =>
      'Saves every step of each run for bug reports (uses disk space).';

  @override
  String get openLogs => 'Open logs folder';

  @override
  String get bugReport => 'Create bug report';

  @override
  String get bugReportHelp =>
      'A zip with logs and settings, without keys and without pictures.';

  @override
  String bugReportDone(String path) {
    return 'Report saved: $path';
  }

  @override
  String unexpectedErrorReported(String path) {
    return 'Something went wrong. A bug report was saved: $path';
  }

  @override
  String get autoBugReport => 'Build a bug report automatically';

  @override
  String get autoBugReportHelp =>
      'After an unexpected error the program saves a report by itself and shows where it is. It stays on this computer.';

  @override
  String get autoBugReportOffTitle => 'Turn off automatic bug reports?';

  @override
  String get autoBugReportOffText =>
      'This is an important feature: the report keeps what happened right at the moment of the error, so the problem can be found and fixed. It stays only on your computer and is never sent anywhere; it has no API keys and no page images.\n\nWithout it, a report has to be built by hand after an error, and details may already be lost.';

  @override
  String get autoBugReportKeepOn => 'Keep it on';

  @override
  String get allowAccessibility =>
      'Let the Narrator and other programs read the window';

  @override
  String get allowAccessibilityHelp =>
      'Off by default: the window engine (Flutter) can close the program with an error when such a program reads the window while it changes. Turn it on if you use the Narrator or voice access. Works at once.';

  @override
  String get lastCrashTitle => 'The program closed last time';

  @override
  String lastCrashCrashed(String time, String what, String place) {
    return '$time the program closed because of an error: $what $place.';
  }

  @override
  String lastCrashUnclean(String time) {
    return 'The session started $time ended unexpectedly: the program was closed from outside (for example, End task), the computer turned off or memory ran out. The cause was not recorded.';
  }

  @override
  String lastCrashMore(String count) {
    return '$count more such record(s) — in the bug report.';
  }

  @override
  String get lastCrashAccessibilityHint =>
      'Such an error of the window engine happens when another program reads the window. That reading is now off by default (Settings → General).';

  @override
  String get lastCrashDetails => 'Details';

  @override
  String get lastCrashReport => 'Create a bug report';

  @override
  String get lastCrashOk => 'OK';

  @override
  String get crashWhatAccess => 'access to memory that is not there';

  @override
  String get crashWhatStack => 'stack overflow';

  @override
  String get crashWhatHeap => 'damaged memory';

  @override
  String get crashWhatAbort => 'emergency stop';

  @override
  String crashWhatOther(String code) {
    return 'error $code';
  }

  @override
  String get crashPlaceWindowEngine => 'in the window engine (Flutter)';

  @override
  String get crashPlaceNeuralEngine =>
      'in the neural network engine (ONNX Runtime)';

  @override
  String get crashPlaceLanguageModels =>
      'in the language model engine (llama.cpp)';

  @override
  String get crashPlacePictures => 'in picture processing (OpenCV)';

  @override
  String get crashPlaceProgram => 'in the program itself';

  @override
  String get crashPlaceUnknown => 'at an unknown place';

  @override
  String crashPlaceOther(String module) {
    return 'in $module';
  }

  @override
  String get autoBugReportTurnOff => 'Turn off';

  @override
  String get translator => 'Translator';

  @override
  String get privacyLocalBadge => 'On this computer';

  @override
  String get privacyLanBadge => 'Local network';

  @override
  String get privacyCloudBadge => 'Internet';

  @override
  String get sendsDataNoAddress =>
      'No server address yet. The text will go to the server whose address you enter.';

  @override
  String sendsDataWarning(String host) {
    return 'Sends text outside this computer: $host';
  }

  @override
  String get savedSecurely =>
      'Stored in Windows secure storage, never in files or logs. Each translator (and later each online text recognizer) keeps its own key. A saved key is never shown in full, only its last 4 characters.';

  @override
  String get secretSet => 'Saved';

  @override
  String get secretNotSet => 'Not set';

  @override
  String get secretRemove => 'Delete key';

  @override
  String get approvals => 'Allowed servers';

  @override
  String get approvalsNone => 'None yet; the app asks before sending anything.';

  @override
  String get revoke => 'Revoke';

  @override
  String get extraContext => 'Extra context for the translator';

  @override
  String get extraContextHelp =>
      'For example names, setting or tone of the comic.';

  @override
  String get sendPageImage => 'Send page image';

  @override
  String get sendPageImageHelp =>
      'Helps some models understand the scene; the whole page is sent to the translator.';

  @override
  String get detector => 'Text detection';

  @override
  String get ocr => 'Text recognition';

  @override
  String get readLevel => 'Recognition quality';

  @override
  String get readLevelScreens => 'Recognition quality for sites and games';

  @override
  String get readLevelSimple => 'Simple — as before';

  @override
  String get readLevelMedium => 'Medium (default)';

  @override
  String get readLevelHigh => 'High';

  @override
  String get readLevelUltra => 'Ultra';

  @override
  String get levelAuto => 'Pick the level by memory automatically';

  @override
  String levelAutoHelp(String level, String need, String budget) {
    return 'Now: $level, needs ≈ $need of the $budget the networks may take here.';
  }

  @override
  String levelAutoHelpUnknown(String level, String need) {
    return 'Now: $level, needs ≈ $need.';
  }

  @override
  String get levelAutoInfo =>
      'The app takes the highest of the levels Simple, Medium and High that fits this device\'s memory (chosen at start). On a computer the networks may take all memory but 4 GB and at most 60%; on a phone 45% (12 GB → 5.4 GB). Ultra is very slow, so only by hand. Choosing a level yourself turns the automatic choice off.';

  @override
  String get readLevelInfo =>
      'Levels apply to English, Japanese, Korean and Chinese, including blocks identified in Auto.\n• Simple uses the base OCR.\n• Medium stops after the fast pass. For English, a second model is checked against the dictionary. For Japanese, Korean and Chinese, PP-OCR checks uncertain readings and compares Japanese manga-ocr blocks when applicable.\n• High uses the Medium check, then PaddleOCR-VL rereads doubtful blocks.\n• Ultra uses PaddleOCR-VL on every eligible block. If the slow model is unavailable, the base reading is used. PaddleOCR-VL is a separate download (1.8 GB).\nOther languages use the base OCR.';

  @override
  String get inpainter => 'Text removal';

  @override
  String get cleanLevel => 'Text removal quality';

  @override
  String get cleanLevelSimple => 'Simple — as before';

  @override
  String get cleanLevelMedium => 'Medium';

  @override
  String get cleanLevelHigh => 'High (default)';

  @override
  String get cleanLevelCustom => 'Custom combination';

  @override
  String get cleanLevelInfo =>
      'How text is removed from the page (times on a slow laptop without a graphics card, per page on average):\n• Simple — as before: a mask by the algorithm with a margin around the letters, repainted by the AOT network. About 4 s.\n• Medium — the comic-text-detector network finds the letters themselves and AOT repaints only them: the drawing next to the text is hardly touched, 2–4 times fewer letter remains. About 6 s.\n• High — the same, repainted by LaMa: best on grey screentone and drawings. About 7 s, plus 8 s on the first run. Large pages take longer (up to 15–20 s).\nWhite bubbles are filled at once, without a network, on every level. comic-text-detector is a separate download (82 MB, GPL-3.0 licence); until it is there, the mask of Simple is used.';

  @override
  String get colourLetters =>
      'Find coloured letters over the drawing by their colour';

  @override
  String get colourLettersInfo =>
      'Medium and High: comic-text-detector sees coloured letters on plain background but often misses them over hatching or screentone. Then the colour of the letters it found is looked for in the whole text block, and the rest of the letters are removed too. It works only when almost all the found letters are of one bright colour and there is no such colour in the drawing around the text; black, white and grey text is not affected. Turn it off if a piece of the drawing of the same colour inside the text gets removed.';

  @override
  String get hdStrategy => 'Cleaning large pages';

  @override
  String get hdResize => 'Shrink (faster)';

  @override
  String get hdCrop => 'In pieces (more precise)';

  @override
  String get hdOriginal => 'Full size (slow)';

  @override
  String get resizeLimit => 'Shrink to (px, long side)';

  @override
  String get cropMargin => 'Piece margin (px)';

  @override
  String get cropTrigger => 'Use pieces from (px)';

  @override
  String get textPrep => 'Preparing small text for reading';

  @override
  String get textPrepScreens =>
      'Preparing small text for reading (sites and games)';

  @override
  String get fixCyrillic => 'Fix Latin look-alikes in Cyrillic text';

  @override
  String get fixCyrillicHelp =>
      '\"HET\" becomes \"НЕТ\"; may also change Latin words.';

  @override
  String get font => 'Font';

  @override
  String get fontDefault => 'Pangolin (built in)';

  @override
  String get minFontSize => 'Smallest size (pt)';

  @override
  String get maxFontSize => 'Largest size (pt)';

  @override
  String get textColor => 'Text colour';

  @override
  String get outline => 'Outline';

  @override
  String get outlineColor => 'Outline colour';

  @override
  String get outlineWidth => 'Outline width';

  @override
  String get upperCase => 'Upper case';

  @override
  String get alignment => 'Alignment';

  @override
  String get alignLeft => 'Left';

  @override
  String get alignCenter => 'Centre';

  @override
  String get alignRight => 'Right';

  @override
  String get placeInBlock => 'Centre the text in its bubble';

  @override
  String get lineSpacing => 'Line spacing';

  @override
  String get bold => 'Bold';

  @override
  String get italic => 'Italic';

  @override
  String get underline => 'Underline';

  @override
  String get upscaleHelp =>
      'On small pages the translation is drawn on an enlarged copy, so the letters stay sharp. The method only affects the picture.';

  @override
  String get upscaleMode => 'When to enlarge';

  @override
  String get upscaleAuto => 'Automatically (small pages)';

  @override
  String get upscaleOff => 'Never';

  @override
  String get upscaleWidth => 'To width';

  @override
  String get upscaleWidthValue => 'Width (px)';

  @override
  String get upscaleMethod => 'Method';

  @override
  String get upscaleFast => 'Fast (Lanczos)';

  @override
  String get upscaleGood => 'Good (neural network) — coming later';

  @override
  String get upscaleBest => 'Best (larger neural network) — coming later';

  @override
  String get imageFormat => 'Image format';

  @override
  String get formatSource => 'Same as the original';

  @override
  String get autoExport => 'After \"Translate all\", also save';

  @override
  String get autoExportHelp =>
      'Into a comic_translate_<date> folder next to the original files.';

  @override
  String get exportRawText => 'Recognized text';

  @override
  String get exportTranslatedText => 'Translated text';

  @override
  String get exportCleaned => 'Cleaned pages';

  @override
  String get modelsFolder => 'Models folder';

  @override
  String get modelsFolderHelp =>
      'Models already downloaded are not moved; copy them or use Import.';

  @override
  String get changeFolder => 'Change…';

  @override
  String get defaultFolder => 'Default';

  @override
  String get open => 'Open';

  @override
  String get importModels => 'Import from disk…';

  @override
  String get importModelsHelp =>
      'Model files or zip archives copied from another computer; they are recognized by checksum.';

  @override
  String importModelsDone(String count) {
    return 'Installed model files: $count';
  }

  @override
  String get modelInstalled => 'Downloaded';

  @override
  String get modelMissing => 'Not downloaded';

  @override
  String get modelCorrupt => 'Damaged';

  @override
  String get verify => 'Check';

  @override
  String get delete => 'Delete';

  @override
  String deleteModelConfirm(String name) {
    return 'Delete $name? It can be downloaded again later.';
  }

  @override
  String get verifyOk => 'Files are intact';

  @override
  String verifyBad(String files) {
    return 'Damaged files: $files';
  }

  @override
  String get aboutIndependent =>
      'An independent project based on ogkalu2/comic-translate; not the official version.';

  @override
  String get aboutPrivacy =>
      'No accounts, no telemetry. Data leaves this computer only for a translator you choose, and the app asks first.';

  @override
  String get license => 'License: Apache 2.0';

  @override
  String get dataFolder => 'Data folder';

  @override
  String get thirdPartyLicenses => 'Third-party licenses';

  @override
  String aboutAuthor(String author) {
    return 'Author: $author';
  }

  @override
  String version(String version) {
    return 'Version $version';
  }

  @override
  String get drawingPages => 'Drawing the edited pages…';

  @override
  String get toolPan => 'Hand: move the page, click a bubble to select it (H)';

  @override
  String get toolBoxes =>
      'Boxes: draw a box around text, move or resize it (R)';

  @override
  String get toolText => 'Translation: move, resize and turn the text (T)';

  @override
  String get toolBrush =>
      'Brush: paint what to clean (B). Shift + click: a straight line from the last point';

  @override
  String get toolEraser =>
      'Eraser: remove parts of the mask (E). Shift + click: a straight line from the last point';

  @override
  String get brushSize => 'Brush size ([ and ])';

  @override
  String get toolFitMask =>
      'Fit to letters (G): a click on a red piece of the mask shrinks it around the letters. Shift + click picks several pieces for the \"Fit\" button';

  @override
  String get fitMargin => 'Margin around the letters';

  @override
  String get toolPipette =>
      'Mask pipette (I): a click on a letter adds its colour; the mask takes that colour inside the text boxes at once';

  @override
  String get colourModeHelp =>
      'The mask by the colour of the letters. The pipette looks in the selected box, else in all boxes of the page, else over the whole page (the choice is next to the colours). Auto: coloured letters over the drawing are looked for by the Mask step (as in the settings, Text removal). Pipette: click letters to add their colour to the mask. Off: no colour search';

  @override
  String get colourAuto => 'Auto';

  @override
  String get colourPick => 'Pipette';

  @override
  String get colourOff => 'Off';

  @override
  String get pipetteHint => 'Click a letter';

  @override
  String pipetteColour(String colour) {
    return '$colour: click to remove this colour';
  }

  @override
  String get pipetteTolerance =>
      'Colour precision: to the right wider (the faint edges of the letters too), to the left the colour itself only. A drawing of another colour is never taken';

  @override
  String pipetteWhereBlock(int n) {
    return 'box $n';
  }

  @override
  String pipetteWhereBlocks(String list) {
    return 'boxes $list';
  }

  @override
  String get pipetteWhereAll => 'all boxes';

  @override
  String get pipetteWherePage => 'whole page';

  @override
  String pipetteWhereLetters(String where) {
    return 'letters: $where';
  }

  @override
  String pipetteWhereEverything(String where) {
    return 'everything: $where';
  }

  @override
  String get pipetteScopeLetters => 'Letters in the boxes';

  @override
  String get pipetteScopeBoxes => 'Everything in the boxes';

  @override
  String get pipetteScopePage => 'Whole page';

  @override
  String get pipetteScopeHelp =>
      'Where to look for the colour. Letters in the boxes: only pieces of the colour lying whole inside a box; the drawing of the same colour around a bubble runs off the box and is not taken. Everything in the boxes: all of the colour in a box (with a small margin). Whole page: everywhere. Without boxes, the whole page';

  @override
  String get fitAll => 'Fit all';

  @override
  String fitPicked(int n) {
    return 'Fit ($n)';
  }

  @override
  String get fitButtonHelp =>
      'Fits the picked pieces of the mask to the letters. Shift + click on a piece picks it or unpicks it. With none picked: every piece of the mask on the page';

  @override
  String get fitNoPiece => 'No mask here: click a red piece';

  @override
  String fitNoLetters(int n) {
    return 'No letters found (pieces: $n); left as they were';
  }

  @override
  String fitDone(int n) {
    return 'Pieces fitted: $n';
  }

  @override
  String get clearMask => 'Remove the whole mask';

  @override
  String get undo => 'Undo (Ctrl+Z)';

  @override
  String get redo => 'Redo (Ctrl+Y)';

  @override
  String get stepDetect => 'Find text';

  @override
  String get stepDetectHelp =>
      'finds the text on this page and puts boxes around it';

  @override
  String get stepRecognize => 'Recognize';

  @override
  String get stepRecognizeHelp => 'reads the text in the boxes';

  @override
  String get stepTranslate => 'Translate';

  @override
  String get stepTranslateHelp =>
      'translates the recognized text of this page (finds and reads it first if needed)';

  @override
  String get stepTranslateMore => 'Read, translate or both';

  @override
  String get stepReadAndTranslate => 'Read and translate';

  @override
  String get stepReadAndTranslateHelp =>
      'Two steps: reads every box again with the selected OCR engine, then passes the text to the selected translator. One request: when a model by key reads, with “Read and translate in one request” in its settings.';

  @override
  String get stepReadAndTranslateTogether =>
      'Read and translate in one request';

  @override
  String get stepReadAndTranslateTogetherHelp =>
      'The model by key reads every box again and translates it in the same requests.';

  @override
  String get stepMask => 'Mask';

  @override
  String get stepMaskHelp =>
      'marks the letters to remove in red; correct it with the brush and the eraser';

  @override
  String get stepClean => 'Clean';

  @override
  String get stepCleanHelp => 'removes the marked text from the picture';

  @override
  String get fontFile => 'Font file…';

  @override
  String get fontSize => 'Size';

  @override
  String get sizeAuto => 'Auto';

  @override
  String get sizeUnknown =>
      'The size is chosen once the bubble has a translation';

  @override
  String get colorAuto => 'As in the original';

  @override
  String get textStyle => 'Style';

  @override
  String get verticalText => 'Vertical text';

  @override
  String get rotation => 'Rotation';

  @override
  String get styleToAll => 'To all on the page';

  @override
  String get styleReset => 'Reset';

  @override
  String get findReplace => 'Find and replace (Ctrl+F)';

  @override
  String get noBlocksHint =>
      'No text boxes on this page yet. Use “Find text” above the page, “Translate all”, or draw boxes with the Boxes tool.';

  @override
  String get recognizeBlock => 'Recognize this box again';

  @override
  String get translateBlock => 'Translate this box again';

  @override
  String get deleteBlock => 'Delete the box (Delete)';

  @override
  String get deselect => 'Close (Esc)';

  @override
  String get sourceText => 'Recognized text';

  @override
  String get ocrCompareReadings => 'Compare OCR readings';

  @override
  String get ocrCurrentReading => 'Current text';

  @override
  String get ocrOtherReading => 'Other reading';

  @override
  String get ocrUseOtherReading => 'Use other reading';

  @override
  String get translationText => 'Translation';

  @override
  String get textLook => 'Look of the text';

  @override
  String get findHint => 'Find';

  @override
  String get matchCase => 'Match case';

  @override
  String get wholeWord => 'Whole words';

  @override
  String get useRegex => 'Regular expression';

  @override
  String get preserveCase =>
      'Preserve case: the replacement takes the case of the found text (hello → world, HELLO → WORLD, Hello → World)';

  @override
  String get previousMatch => 'Previous (Shift+Enter)';

  @override
  String get nextMatch => 'Next (Enter)';

  @override
  String get searchInTranslation => 'In translations';

  @override
  String get searchInSource => 'In recognized text';

  @override
  String get searchAllPages => 'All pages';

  @override
  String get searchThisPage => 'This page';

  @override
  String badRegex(String error) {
    return 'Not a valid regular expression: $error';
  }

  @override
  String matchesSummary(String count, String pages) {
    return 'Found: $count on $pages page(s)';
  }

  @override
  String get replaceHint => 'Replace with';

  @override
  String get replace => 'Replace';

  @override
  String get replaceAll => 'Replace all';

  @override
  String replacedCount(String count) {
    return 'Replaced: $count';
  }

  @override
  String get shortcutsTitle => 'Keyboard shortcuts';

  @override
  String get shortcutsTooltip => 'Keyboard shortcuts (F1)';

  @override
  String get keysGroupFiles => 'Pages';

  @override
  String get keysGroupTools => 'Tools';

  @override
  String get keysGroupEdit => 'Editing';

  @override
  String get keysGroupMouse => 'Mouse';

  @override
  String get keyOpen => 'Open files';

  @override
  String get keyTranslateAll => 'Translate all';

  @override
  String get keyPan => 'Hand: move the page, select a bubble';

  @override
  String get keyBoxes => 'Boxes around the text';

  @override
  String get keyText => 'Move, resize and turn the translation';

  @override
  String get keyBrush => 'Brush: mark what to clean';

  @override
  String get keyEraser => 'Eraser: unmark';

  @override
  String get keyFitMask => 'Fit the mask to the letters';

  @override
  String get keyPipette => 'Mask pipette';

  @override
  String get keyUndo => 'Undo';

  @override
  String get keyRedo => 'Redo';

  @override
  String get keyDelete => 'Delete the selected box';

  @override
  String get keyDeselect => 'Deselect the bubble';

  @override
  String get keyFind => 'Find and replace';

  @override
  String get keyFindNext => 'Next / previous match (in the find field)';

  @override
  String get mouseWheel => 'Wheel';

  @override
  String get mouseWheelHelp => 'Zoom in and out';

  @override
  String get mouseMiddle => 'Middle button, drag';

  @override
  String get mouseMiddleHelp => 'Move the page with any tool';

  @override
  String get mouseDouble => 'Double click on a translation';

  @override
  String get mouseDoubleHelp =>
      'Edit its text in the right panel (Translation tool)';

  @override
  String get keysNote =>
      'Keys without Ctrl or Alt do nothing while you type in a text field. They work with any keyboard layout. To change them: Settings → Keys.';

  @override
  String get keysGroupWindow => 'Window';

  @override
  String get keyHelp => 'This list of keys';

  @override
  String get keyFullScreen => 'Full screen on and off';

  @override
  String get keyPreviousPage => 'Previous page';

  @override
  String get keyNextPage => 'Next page';

  @override
  String get keyBrushSmaller => 'Smaller brush';

  @override
  String get keyBrushLarger => 'Larger brush';

  @override
  String get settingsKeys => 'Keys';

  @override
  String get keysSettingsHelp =>
      'Click an action to give it another key or combination. Keys without Ctrl or Alt do nothing while you type in a text field.';

  @override
  String get keysNone => 'no key';

  @override
  String get keysChange => 'Change the key';

  @override
  String get keysDefault => 'Back to the default key';

  @override
  String keysCaptureTitle(String action) {
    return 'New key: $action';
  }

  @override
  String get keysCaptureBody =>
      'Press a key or a combination with Ctrl, Shift or Alt.';

  @override
  String keysCaptureTaken(String action) {
    return 'Now used by \"$action\": it will be taken from there.';
  }

  @override
  String get keysCaptureReserved =>
      'Text fields and windows need this key; choose another one.';

  @override
  String get keysCaptureNoKey => 'No key';

  @override
  String get fullScreenOn => 'Full screen. Press F11 to leave it.';

  @override
  String secretSavedTail(String tail) {
    return 'Saved: …$tail';
  }

  @override
  String get secretShow => 'Show what you typed';

  @override
  String get secretHide => 'Hide';

  @override
  String get secretReplace => 'Replace';

  @override
  String get secretReplaceHint => 'Paste a new key to replace the saved one';

  @override
  String get secretRemoveTitle => 'Delete the key?';

  @override
  String get secretRemoveBody =>
      'The saved key is removed from Windows secure storage. To translate with this service again, paste the key anew. The key itself stays valid on the service\'s site: revoke it there if you no longer need it.';

  @override
  String get keyStatusCheck => 'Key details';

  @override
  String get keyStatusRefresh => 'Refresh key details';

  @override
  String keyStatusHelp(String host) {
    return 'Asks $host for the key name, its limit and what is left. Only the key is sent, and only when you press the button; the answer stays until the program closes.';
  }

  @override
  String get keyStatusNeedsKey => 'Save the API key first';

  @override
  String get keyStatusChecking => 'Checking…';

  @override
  String keyStatusLimit(String limit, String used, String left) {
    return 'Limit $limit, spent $used, left $left';
  }

  @override
  String keyStatusNoLimit(String used) {
    return 'The key has no limit. Spent: $used';
  }

  @override
  String keyStatusToday(String today, String month) {
    return 'Spent today (UTC): $today, this month: $month';
  }

  @override
  String get keyStatusDelay =>
      'The service updates these numbers a few minutes late; the usage below is counted at once.';

  @override
  String get keyStatusResetDaily => 'The limit starts again every day.';

  @override
  String get keyStatusResetWeekly => 'The limit starts again every week.';

  @override
  String get keyStatusResetMonthly => 'The limit starts again every month.';

  @override
  String keyStatusFree(String used, String limit, String left) {
    return 'Free models today: $used of $limit requests, $left left';
  }

  @override
  String get keyStatusFreeNote =>
      'Free models also allow about 20 requests per minute; the server does not report that limit in advance.';

  @override
  String keyStatusLabel(String label) {
    return 'Key: $label';
  }

  @override
  String priceHint(String requests, String cost) {
    return 'Earlier requests of this model ($requests): about $cost for 10 bubbles (about a page).';
  }

  @override
  String get keyStatusFreeTier =>
      'Free account: no credits were ever bought, so free models allow fewer requests a day.';

  @override
  String get keyStatusPaidTier =>
      'Credits were bought for this account: free models allow more requests a day.';

  @override
  String get modelsChoose => 'Choose…';

  @override
  String modelsChooseHelp(String host) {
    return 'The list of models from $host; your key does not go along';
  }

  @override
  String modelsTitle(String host) {
    return 'Models of $host';
  }

  @override
  String modelsHelp(String host) {
    return 'The list comes from $host; nothing of yours goes along (not the key either). Prices are per million tokens (a token is about 3–4 letters): for the request and for the answer. Free models allow a limited number of requests a day (see \"Key details\" in the translator settings).';
  }

  @override
  String get modelsSearch => 'Search: name or id';

  @override
  String get modelsNewest => 'Newest first';

  @override
  String get modelsCheapest => 'Cheapest first';

  @override
  String get modelsByName => 'By name';

  @override
  String get modelsByContext => 'Longest context first';

  @override
  String get modelsFreeOnly => 'Free only';

  @override
  String get modelsVisionOnly => 'Takes pictures';

  @override
  String get modelsVisionHelp =>
      'Needed when the page image goes to the translator (\"Send the page image\")';

  @override
  String get modelsVisionUnknown =>
      'The server does not tell which models take pictures: pick one by the service\'s documentation.';

  @override
  String modelsCount(int shown, int total) {
    return 'Shown: $shown of $total';
  }

  @override
  String get modelsFree => 'free';

  @override
  String modelsPrice(String prompt, String completion) {
    return 'request $prompt · answer $completion per million';
  }

  @override
  String modelsContext(String tokens) {
    return 'context $tokens';
  }

  @override
  String get modelsVision => 'takes pictures';

  @override
  String get modelsNone => 'No models like that';

  @override
  String modelsFailed(String reason) {
    return 'Could not get the list: $reason';
  }

  @override
  String get modelsRetry => 'Try again';

  @override
  String get modelsRefresh => 'Get the list again';

  @override
  String get historyOpen => 'Request history';

  @override
  String get historyPage => 'What the translator answered';

  @override
  String get historyTitle => 'Translator history';

  @override
  String historyHelp(String keep) {
    return 'The last $keep requests over the network, from comic pages and from the Screen Translator: what went to the model and what came back, as it came. Kept only on this device; the key never goes in. Pictures only when “Keep the pictures sent to models” is on.';
  }

  @override
  String historyOnlyPage(String page) {
    return 'Only $page';
  }

  @override
  String historyCount(int shown, int total) {
    return 'Shown: $shown of $total';
  }

  @override
  String get historyNone =>
      'No requests yet. They appear here after a translation through OpenRouter or your own server.';

  @override
  String get historyNoneForPage =>
      'No requests for this page. Turn the filter off to see all.';

  @override
  String historyOk(int count) {
    return 'Bubbles translated: $count';
  }

  @override
  String historyMissing(int got, int total) {
    return 'Translated $got of $total: the answer has nothing for some bubbles';
  }

  @override
  String historyFailed(String error) {
    return 'Error: $error';
  }

  @override
  String historySeconds(String seconds) {
    return '$seconds s';
  }

  @override
  String get historyImage => 'with the page image';

  @override
  String historyTokens(int input, int output) {
    return 'tokens: $input in, $output out';
  }

  @override
  String historyWarnings(String warnings) {
    return 'Found when reading the answer: $warnings';
  }

  @override
  String get historySent => 'Sent';

  @override
  String get historyReply => 'Answer (as it came)';

  @override
  String get historyNoReply => '(no answer)';

  @override
  String get historyClear => 'Clear the history';

  @override
  String get historyClearAsk => 'Clear the whole history of requests?';

  @override
  String get historyCopied => 'Copied';

  @override
  String get historyAgain => 'the missing ones again';

  @override
  String get untranslatedMark => 'no translation';

  @override
  String get untranslatedHelp =>
      'The translator\'s answer had nothing for this bubble: it keeps its original lettering. Type a translation, or press \"Translate\" on the bubble.';

  @override
  String get reportUntranslated =>
      'Bubbles without a translation (their lettering stays):';

  @override
  String get reportUnread =>
      'Bubbles the model left unread (they have no text; \"Recognize\" on the bubble reads it again):';

  @override
  String reportUntranslatedCount(int count) {
    return 'bubbles: $count';
  }

  @override
  String keyStatusFailed(String reason) {
    return 'Could not check: $reason';
  }

  @override
  String keyStatusAt(String time) {
    return 'Checked at $time';
  }

  @override
  String get usageTitle => 'Usage on this computer';

  @override
  String get usageHelp =>
      'The program counts the requests from the servers\' replies. The counter is kept only on this computer and is never sent anywhere. Tokens marked ≈ are estimated: that server does not report them.';

  @override
  String get usageNone => 'No requests to translation servers yet.';

  @override
  String get usageModel => 'Model';

  @override
  String get usageToday => 'Today';

  @override
  String get usageTotal => 'Total';

  @override
  String usageRequests(String count) {
    return 'requests: $count';
  }

  @override
  String usageTokens(String count) {
    return 'tokens: $count';
  }

  @override
  String usageCost(String cost) {
    return 'cost: $cost';
  }

  @override
  String usageSince(String date) {
    return 'Counted since $date';
  }

  @override
  String get usageReset => 'Reset the counter';

  @override
  String get usageResetTitle => 'Reset the counter?';

  @override
  String get usageResetBody =>
      'The local counter starts from zero. Nothing changes on the servers or in your account.';

  @override
  String get reset => 'Reset';

  @override
  String get openProject => 'Open project…';

  @override
  String get saveProject => 'Save project (Ctrl+S)';

  @override
  String get saveProjectAs => 'Save project as… (Ctrl+Shift+S)';

  @override
  String get recentProjects => 'Recent projects';

  @override
  String get projectFileType => 'Comic Translate Screen projects';

  @override
  String get untitledProject => 'Untitled';

  @override
  String projectSavedAt(String time) {
    return 'Saved at $time';
  }

  @override
  String get projectSaving => 'Saving…';

  @override
  String get projectUnsaved => 'Not saved';

  @override
  String get projectNoFile => 'Not saved in a project yet (Ctrl+S)';

  @override
  String projectSaveFailed(String error) {
    return 'Could not save the project: $error';
  }

  @override
  String projectOpenFailed(String error) {
    return 'Could not open the project: $error';
  }

  @override
  String get projectNewer =>
      'it was saved by a newer version of the program; please update it';

  @override
  String get projectNotProject =>
      'this is not a Comic Translate Screen project';

  @override
  String get projectDamaged => 'the file is damaged';

  @override
  String get unsavedTitle => 'Save the changes?';

  @override
  String get unsavedNew =>
      'The pages and edits are not saved in a project yet. Unless you save them, they will be lost.';

  @override
  String unsavedProject(String name) {
    return '“$name” has unsaved changes.';
  }

  @override
  String get dontSave => 'Don\'t save';

  @override
  String get saveAs => 'Save as…';

  @override
  String get recoveryTitle => 'Restore your previous work?';

  @override
  String recoveryBody(String pages, String time) {
    return 'Last time the program closed without saving your work. A copy was kept: $pages page(s), $time.';
  }

  @override
  String get recoveryRestore => 'Restore';

  @override
  String get recoveryDiscard => 'Delete the copy';

  @override
  String get recoveryRestored =>
      'Your previous work is back. Save it as a project to keep it.';

  @override
  String get fileNotFound => 'File not found';

  @override
  String get removeFromList => 'Remove from the list';

  @override
  String get settingsProjects => 'Projects';

  @override
  String get projectAutosave => 'Save projects automatically';

  @override
  String get projectAutosaveHelp =>
      'A project that has a file saves itself a couple of seconds after every change and after every page of “Translate all”. Work that is not saved in a project yet is copied soon after the pages are opened and then regularly (below), so it can be restored after a crash.';

  @override
  String get openingProject => 'Opening the project…';

  @override
  String get keySave => 'Save the project';

  @override
  String get keySaveAs => 'Save the project as a new file';

  @override
  String get exportWhat => 'What to save';

  @override
  String get exportTranslatedPages => 'Pages with the translation';

  @override
  String get exportCleanedPages => 'Cleaned pages (text removed)';

  @override
  String get exportRecognizedJson => 'Recognized text (JSON)';

  @override
  String get exportTranslatedJson => 'Translation as text (JSON)';

  @override
  String get exportWhere => 'Save as';

  @override
  String get exportFolder => 'Folder';

  @override
  String get exportReaderNote =>
      'CBZ, CB7 and PDF are for comic readers: they hold pictures of one kind (with the translation if it is chosen), without texts.';

  @override
  String get exportNeeds7zip => 'CB7 needs 7-Zip installed';

  @override
  String get exportPdfFormat =>
      'In a PDF, PNG keeps every pixel; the other formats become JPEG.';

  @override
  String get exportWhich => 'Pages';

  @override
  String exportAllPages(String count) {
    return 'All finished pages ($count)';
  }

  @override
  String get exportCurrentPage => 'Only the current page';

  @override
  String exportByChapter(String count) {
    return 'A separate file for each chapter ($count)';
  }

  @override
  String get exportStart => 'Export…';

  @override
  String get exportingPages => 'Exporting…';

  @override
  String exportSaved(String path) {
    return 'Saved: $path';
  }

  @override
  String get fontAdd => 'Add a font…';

  @override
  String get fontAddHelp =>
      'Fonts are copied into the program\'s folder and appear in every font list. A project keeps the fonts its bubbles use.';

  @override
  String fontsAdded(String count) {
    return 'Fonts added: $count';
  }

  @override
  String get fontRemove => 'Remove the font';

  @override
  String get boxesAll => 'All boxes';

  @override
  String boxesGrow(String px) {
    return 'Make all boxes larger by $px px';
  }

  @override
  String boxesShrink(String px) {
    return 'Make all boxes smaller by $px px';
  }

  @override
  String get boxesDeleteAll => 'Delete all boxes of the page';

  @override
  String get languagesForAll => 'Use this page\'s languages for all pages';

  @override
  String pagesPicked(String count) {
    return 'Pages selected: $count';
  }

  @override
  String get pagesPickedClear => 'Clear the selection';

  @override
  String stepsForPicked(String count) {
    return 'for $count selected pages';
  }

  @override
  String get mousePickPages => 'Ctrl / Shift + click on a page';

  @override
  String get keyPickPages => 'Select several pages for the steps';

  @override
  String get mousePickBubbles => 'Ctrl / Shift + click on a bubble';

  @override
  String get keyPickBubbles =>
      'Pick several bubbles (on the page and in the Text panel): the look, who speaks, the steps and delete go to all of them; the picked boxes are dragged together';

  @override
  String get settingsReset => 'Reset this section';

  @override
  String get settingsResetAll => 'Reset all settings';

  @override
  String get settingsResetTitle => 'Reset the settings?';

  @override
  String settingsResetBody(String name) {
    return 'The settings of “$name” go back to how they were at first. API keys, projects and downloaded models stay.';
  }

  @override
  String get settingsResetAllBody =>
      'Every setting goes back to how it was at first, including the translator\'s server and model and the approved servers. API keys, the recent projects and downloaded models stay. If the models were in another folder, the program looks in the usual folder again (the files stay where they are).';

  @override
  String get settingsResetDone => 'Settings reset';

  @override
  String get mouseGrab => 'Space or Ctrl + left button, drag';

  @override
  String get modelDetector => 'Text and bubble finder (RT-DETR)';

  @override
  String get modelDetectorInfo =>
      'Finds the text and the speech bubbles on a page. Needed always, for every language. Small and fast.';

  @override
  String get modelAot => 'Text removal (AOT)';

  @override
  String get modelAotInfo =>
      'Erases the original text and paints the background under it. The default: fast, fine for weak computers.';

  @override
  String get modelLama => 'Better text removal (LaMa)';

  @override
  String get modelLamaInfo =>
      'Restores the drawing under the text more neatly, especially on grey screentone and under sound effects. Slower and larger than AOT. Used by the High text removal level (Settings → Tools → Text removal quality).';

  @override
  String get modelCtd => 'Letters for text removal (comic-text-detector)';

  @override
  String get modelCtdInfo =>
      'Finds the letters themselves, so that text removal repaints them and not the drawing around them. Used by the Medium and High text removal levels. About 2 s per page. By dmMaze, licence GPL-3.0; file from EarthWL/hiyori-onnx.';

  @override
  String get modelVlm => 'Slow reader (PaddleOCR-VL 1.8)';

  @override
  String get modelVlmInfo =>
      'A picture-to-text network for English, Japanese, Korean and Chinese. High rereads doubtful blocks and Ultra rereads every eligible block. About 2.5 GB of memory. By PaddlePaddle, Apache-2.0 licence.';

  @override
  String get modelVlmLegacyInfo =>
      'Previous version. You can delete its files when you switch to PaddleOCR-VL 1.8.';

  @override
  String get modelOcrEn => 'English';

  @override
  String get modelOcrEnInfo =>
      'Reads English text (PaddleOCR). Needed when the original is in English.';

  @override
  String get modelOcrLatin =>
      'Latin script: French, German, Spanish, Portuguese, Polish and others';

  @override
  String get modelOcrLatinInfo =>
      'Reads Latin letters with accents (PaddleOCR): French, German, Spanish, Italian, Dutch, Portuguese, Polish, Czech, Croatian, Hungarian, Turkish, Swedish, Danish, Norwegian, Finnish, Indonesian, Malay, Filipino, Uzbek.';

  @override
  String get modelOcrEslav => 'Russian, Ukrainian';

  @override
  String get modelOcrEslavInfo =>
      'Reads Russian and Ukrainian text (PaddleOCR, East Slavic Cyrillic). Needed when the original is in Russian or Ukrainian.';

  @override
  String get modelOcrCyrillic => 'Bulgarian, Serbian, Kazakh, Mongolian';

  @override
  String get modelOcrCyrillicInfo =>
      'Reads Cyrillic text with the letters of these languages: ѝ, ђ, љ, њ, ћ, џ, ә, қ, ө, ү and others (PaddleOCR, its Cyrillic model).';

  @override
  String get modelOcrKorean => 'Korean';

  @override
  String get modelOcrKoreanInfo =>
      'Reads Korean text (PaddleOCR): manhwa and webtoons.';

  @override
  String get modelOcrChinese =>
      'Chinese (and large Japanese text; second English reader)';

  @override
  String get modelOcrChineseInfo =>
      'Reads Chinese text (PaddleOCR). For Japanese it is needed too, with manga-ocr: it reads large titles and captions. For English at recognition quality Medium and High it reads every block a second time.';

  @override
  String get modelOcrJapanese => 'Japanese (manga-ocr)';

  @override
  String get modelOcrJapaneseInfo =>
      'Reads Japanese text, also vertical; trained on manga. Works together with the Chinese model.';

  @override
  String get modelOsd => 'Language detection';

  @override
  String get modelOsdInfo =>
      'Tells the language of the original by its letters, for the source language \"Auto\". Small (3.7 MB), runs on the processor.';

  @override
  String get modelsCore => 'Main (always needed)';

  @override
  String get modelsLanguages => 'Text recognition by language';

  @override
  String get modelsLanguagesHelp =>
      'Download only the languages you translate from. When a model is missing, the program offers to download it before translating.';

  @override
  String get modelsExtra => 'Extra';

  @override
  String get modelsTextPrep => 'Text preparation';

  @override
  String get modelsTextPrepHelp =>
      'Neural networks that enlarge small text before recognition. Only the one chosen in \"Recognition → Preparing small text\" is needed.';

  @override
  String modelsNeeded(String language) {
    return 'Download what “$language” needs';
  }

  @override
  String get modelsAll => 'Download all';

  @override
  String get modelsLevel => 'Download for a level';

  @override
  String get modelsLevelSimple => 'Simple';

  @override
  String get modelsLevelMedium => 'Medium';

  @override
  String get modelsLevelHigh => 'High';

  @override
  String get modelsLevelUltra => 'Ultra';

  @override
  String get modelsLevelInfo =>
      'Includes the models for the selected levels of recognition, small text preparation and cleaning, for comics and screens. The list and total size appear before the download. Set the levels in the Recognition and Cleaning sections.';

  @override
  String get modelsVerifyAll => 'Check all';

  @override
  String get modelsNothingNeeded => 'Everything needed is downloaded';

  @override
  String memoryHave(String total, String free) {
    return 'Device memory: $total in all, $free free now.';
  }

  @override
  String memoryNeed(String need) {
    return 'The current settings need about $need (the app and the networks of all steps together).';
  }

  @override
  String get memoryTight =>
      'It needs more than is free now. What may happen: Windows starts moving other programs from memory to disk, so everything slows down, the browser and games may stutter, the first page takes longer. Close other programs or choose a simpler level.';

  @override
  String get memoryShort =>
      'Almost all of the device\'s memory. What may happen: the work goes very slowly (disk instead of memory), the computer may freeze for a while, and the app may close with an out-of-memory error. Choose a simpler level or networks.';

  @override
  String get memoryInfo =>
      'Each step (finding text, reading, preparing small text, cleaning, translating) keeps its network in memory while the app works, so their memory adds up. The numbers were measured on a big page on the processor; on a video card part of it is taken there.';

  @override
  String modelMemory(String size) {
    return 'memory ≈ $size';
  }

  @override
  String modelsLevelMemory(String level, String size) {
    return '$level: needs ≈ $size';
  }

  @override
  String get memoryShowNow => 'Show memory now';

  @override
  String get memoryHideNow => 'Hide';

  @override
  String memoryNow(String app, String used, String total) {
    return 'Now: the app $app, the whole device uses $used of $total (refreshed every 5 s).';
  }

  @override
  String get memoryModelsLoaded => 'Models are loaded.';

  @override
  String get memoryUnload => 'Unload models';

  @override
  String get memoryUnloaded =>
      'Models unloaded, memory freed. The next step loads them again (the first page takes a little longer).';

  @override
  String get memoryUnloadBusy =>
      'Work is running and needs the models. They are freed by themselves 3 minutes after it ends.';

  @override
  String get memoryUnloadInfo =>
      'While the app works, the networks of all steps (finding text, reading, preparing small text, cleaning, offline translation) stay in memory together, so the next page starts at once. A new model does not unload the previous one. After 3 minutes without work the app frees them by itself. This button frees them at once, for example before a game or another heavy program.';

  @override
  String get memoryCriteria =>
      'How it is judged: usual colour, it needs less than is free now; amber, more than is free (other programs get cramped); red, more than 85% of all the device\'s memory.';

  @override
  String modelsSummary(String count, String total, String size) {
    return 'Downloaded $count of $total · $size on disk';
  }

  @override
  String get modelsVerifyAllOk => 'All downloaded models are fine';

  @override
  String modelsVerifyAllBad(String names) {
    return 'Damaged: $names. Download them again.';
  }

  @override
  String get useGpuInfo =>
      'Text finding, recognition and cleaning run on the graphics card through DirectML, which is part of Windows and works with NVIDIA, AMD and Intel. On a weak or old card it may be no faster than the processor. Translation is not sped up: it runs on the translator\'s server.';

  @override
  String get gpuChecking => 'Checking the graphics card…';

  @override
  String get speedTestButton => 'Test the speed';

  @override
  String get speedTestTitle => 'Graphics card or processor';

  @override
  String speedTestNeedsModels(String models) {
    return 'The test needs these models: $models. Download them in Settings → Models.';
  }

  @override
  String speedTestRunning(String what) {
    return 'Timing a test page on the $what… (about a minute)';
  }

  @override
  String get speedTestOnCpu => 'processor';

  @override
  String get speedTestOnGpu => 'graphics card';

  @override
  String speedSeconds(String n) {
    return '$n s';
  }

  @override
  String speedTestCpu(String time) {
    return 'Processor: $time per page';
  }

  @override
  String speedTestGpu(String time) {
    return 'Graphics card: $time per page';
  }

  @override
  String speedTestCpuFailed(String reason) {
    return 'Processor: error ($reason)';
  }

  @override
  String speedTestGpuFailed(String reason) {
    return 'Graphics card: failed ($reason)';
  }

  @override
  String get speedTestGpuFaster =>
      'The graphics card is faster: it is better to use it.';

  @override
  String get speedTestCpuBetter =>
      'The processor is as fast or faster: there is no need to switch the graphics card on.';

  @override
  String speedTestSmallGain(String percent) {
    return 'The graphics card is faster by only $percent %: too little to be worth it, the processor is enough.';
  }

  @override
  String get speedTestGpuFailedVerdict =>
      'These models do not run properly on this graphics card: the program will use the processor.';

  @override
  String speedTestReport(String path) {
    return 'A report for the developer is saved: $path';
  }

  @override
  String get speedTestUseGpu => 'Use the graphics card';

  @override
  String get speedTestKeepCpu => 'Keep the processor';

  @override
  String get speedTestUseGpuAnyway => 'Switch it on anyway';

  @override
  String speedTestLast(String cpu, String gpu) {
    return 'Last test: processor $cpu, graphics card $gpu per page.';
  }

  @override
  String get speedTestLastFailed =>
      'Last test: the graphics card failed; the processor is used.';

  @override
  String gpuFallback(String models) {
    return 'The graphics card could not run: $models. These steps go on on the processor; the translation continues. This is remembered: next time they start on the processor (Settings → General).';
  }

  @override
  String get gpuFallbackHint =>
      'If this happens again, switch the graphics card off. To help fix it, build a bug report and send it to the developer.';

  @override
  String speedTestPartial(String models) {
    return 'These steps do not run on this graphics card and stay on the processor (already counted in its time): $models.';
  }

  @override
  String gpuCpuModelsNote(String models) {
    return 'Do not run on this graphics card, so they run on the processor: $models.';
  }

  @override
  String get gpuCpuModelsRetry => 'Try again';

  @override
  String gpuFallbackOcr(String language) {
    return 'text recognition ($language)';
  }

  @override
  String get gpuTurnOff => 'Switch the graphics card off';

  @override
  String gpuFound(String cards) {
    return 'Works: $cards. The most powerful one is used.';
  }

  @override
  String get gpuOnlyIntegrated =>
      'This graphics is built into the processor: it is rarely faster than the processor itself.';

  @override
  String gpuOldDrivers(String cards) {
    return 'Old drivers: $cards. If something goes wrong, update them from the maker\'s site.';
  }

  @override
  String get gpuNotUsableTitle => 'The graphics card cannot be used';

  @override
  String gpuNoCard(String names) {
    return 'No graphics card was found, only the standard Windows display driver ($names).';
  }

  @override
  String gpuDirectmlFailed(String reason) {
    return 'A test run on the graphics card failed: $reason';
  }

  @override
  String get gpuNotUsableTail =>
      'The work stays on the processor: it runs on any computer, only slower. If there is a graphics card, update its driver and try again.';

  @override
  String get testModeInfo =>
      'While it is on, the steps of every processed page are saved: the boxes found, the recognized text, the request to the translator (without the key), the mask, the cleaning and the result. Clicks and edits (font, spacing) are not recorded. A short log is always kept.\n\nWhen something goes wrong:\n1. Turn test mode on.\n2. Do the same thing again.\n3. Press “Make a bug report”.\n4. Send the archive to the developer. Then test mode can be turned off.';

  @override
  String get bugReportInfo =>
      'A report can be made without test mode too: it holds the log and the settings (without API keys). If test mode was on, it also holds the steps of the last run as text (recognized text and translation included), without pictures.';

  @override
  String get extraContextInfo =>
      'Written once and sent to the translator with every page. For example: “Characters: Maya (a girl), Timothy the cat. A comedy. Friends speak informally.” Helps with names, gender and forms of address.';

  @override
  String get sendPageImageInfo =>
      'The model sees the drawing and better understands who speaks and what happens. The picture of the whole page goes to the translator\'s server; requests cost more, and the model must understand images.';

  @override
  String get textPrepInfo =>
      'Pieces of the page with small text (lines thinner than 20 px) are enlarged before recognition; ordinary text is left alone. Without a neural network it is instant. Neural networks restore the shape of the letters but take longer (times on a slow laptop, for a screenshot page of small text): Simple about 1 s, Medium about 2 s (best on manga screenshots), High about 15 s (best overall, the default for comics); faster with the graphics card. For sites and games Plain ×1.5 is best. The program offers to download the model it needs.';

  @override
  String get hdStrategyField => 'How to clean large pages';

  @override
  String get hdStrategyInfo =>
      'The cleaning network is trained on small pictures.\n• Shrink (default): a copy of the page is shrunk to the limit and cleaned; only the cleaned places are put back on the full-size page. Fast.\n• In pieces: the parts around the text are cleaned at full size. More precise on large pages, but slower.\n• Full size: the whole page at once. The slowest, needs much memory.';

  @override
  String get resizeLimitInfo =>
      'The long side of the shrunk copy, in pixels. Larger is neater but slower. 960 is the original\'s value.';

  @override
  String get cropMarginInfo =>
      'How much background around the text goes into a piece: the network needs to see what to paint in.';

  @override
  String get cropTriggerInfo =>
      'Pages smaller than this (long side) are cleaned whole, not in pieces.';

  @override
  String get fontSizeInfo =>
      'The program picks the font size itself so that the translation fits the bubble, within these limits. When even the smallest does not fit, the page may be enlarged (see “Enlarging”).';

  @override
  String get lineSpacingInfo =>
      '1 is normal spacing, 1.5 is half as much again. A single bubble can have its own in “Text style”.';

  @override
  String get outlineWidthInfo =>
      'The outline is a light (or dark) edge around the letters so that the text reads over the drawing. The width is in pixels on each side of a letter.';

  @override
  String get imageFormatInfo =>
      '“Same as the source” keeps the format of the original. PNG loses nothing but files are larger; JPG and WEBP are smaller, with a slight loss of quality.';

  @override
  String get webtoonMode => 'Webtoon';

  @override
  String get webtoonModeHelp =>
      'All pages as one strip, as webtoons are read. A bubble cut by the edge between two pages is translated and cleaned whole. Wheel: scroll; Ctrl + wheel: zoom.';

  @override
  String get mouseWheelStrip => 'Webtoon: scroll the strip; with Ctrl: zoom';

  @override
  String get exportStrip => 'Webtoon strip';

  @override
  String get exportStripPages => 'Page by page';

  @override
  String get exportStripSingle => 'One picture';

  @override
  String get exportStripSlices => 'Cut again';

  @override
  String get exportSliceHeight => 'Height of a part, px';

  @override
  String get exportStripHelp =>
      'Each cut goes along an even row near this height (between panels), not through a bubble. Pictures taller than JPEG or WebP allow are saved as PNG.';

  @override
  String get exportStripSingleHelp =>
      'All pages (of each chapter) one below the other in one picture. A very tall picture is saved as PNG.';

  @override
  String get secretShowSaved => 'Show key';

  @override
  String get secretHideSaved => 'Hide key';

  @override
  String get secretCopy => 'Copy';

  @override
  String get secretGetKey => 'Get a key';

  @override
  String get pluginMoreSettings => 'More settings';

  @override
  String get secretCopied => 'Key copied';

  @override
  String get formatPsd => 'PSD (layers for Photoshop)';

  @override
  String get exportPsdHelp =>
      'Each page becomes a Photoshop file: the page as it was, the cleaned places, and the translation as editable text layers. Cleaned pages are saved as PNG.';

  @override
  String get exportPsdPagesOnly => 'PSD files are saved page by page.';

  @override
  String psdImportForeign(String name) {
    return '$name: this PSD was not made by Comic Translate. Its visible picture layers were joined into the page, its text layers became editable text.';
  }

  @override
  String psdImportUnsupported(String name, String features) {
    return '$name: some Photoshop features are not carried over ($features); the page may look a little different.';
  }

  @override
  String get psdFeatureSmartObjects => 'smart objects';

  @override
  String get psdFeatureMasks => 'masks';

  @override
  String get psdFeatureClipping => 'clipping masks';

  @override
  String get psdFeatureAdjustments => 'adjustment layers';

  @override
  String get psdFeatureBlendModes => 'blend modes';

  @override
  String get psdFeatureOpacity => 'layer opacity';

  @override
  String get splitWords =>
      'Split glued words on this page or the selected pages (English): \"REALLIFE\" becomes \"REAL LIFE\"';

  @override
  String get splitWordsBlock => 'Split glued words in this bubble (English)';

  @override
  String splitWordsDone(String count) {
    return 'Words split: $count. Undo with Ctrl+Z.';
  }

  @override
  String get splitWordsNone =>
      'No glued words found (only English text is checked).';

  @override
  String get splitWordsMissing =>
      'The word list is missing from the program folder (data\\flutter_assets\\assets\\dict).';

  @override
  String get splitGluedWords => 'Split glued English words after recognition';

  @override
  String get splitGluedWordsInfo =>
      'On very small text the recognizer often reads two words as one: \"REALLIFE\", \"MYINSTINCTS\". Words missing from the dictionary are split into dictionary words; letters are never changed. The same is done by the button in the text panel, for a page or one bubble.';

  @override
  String get checkLines => 'Check the lines of text before recognition';

  @override
  String get checkLinesInfo =>
      'Comics only. On dense text (a wall of text, text over a drawing, a screenshot of prose) the program sometimes takes several lines for one and reads only a word or two. A quick check finds such blocks, and the \"Text line finder (PP-OCR)\" network finds their lines again: about 1–7 s on a page where it is needed. Ordinary bubbles are not changed, nor are Japanese vertical columns. Usually keep it on. Turn it off if some page reads worse with the check than without it (compare \"Recognize\" with and without it, and tell the author), or if the pages are ordinary comics without dense text and every second counts.';

  @override
  String get contentSwitchedHint =>
      'The boxes on this page were found in the previous mode. The new mode applies when the text is found again.';

  @override
  String get findTextAgain => 'Find text again';

  @override
  String get textPrepSeconds => 'Network time per page';

  @override
  String get textPrepSecondsDefault => '1 min (default)';

  @override
  String minutesShort(String value) {
    return '$value min';
  }

  @override
  String get noTimeLimit => 'No limit';

  @override
  String get textPrepSecondsInfo =>
      'How long the network may enlarge small text on one page. It takes the smallest text first; what it has no time for is enlarged the plain way: at once, slightly lower quality. On a weak laptop \"High\" takes about 4 minutes per million pixels: a manga screenshot 20–60 s, a page covered in small text 10 minutes or more. When quality matters more than time (say, you go for a cup of tea), choose more or \"No limit\". On a graphics card the network does more in the same time.';

  @override
  String get modelLines => 'Text line finder (PP-OCR)';

  @override
  String get modelLinesInfo =>
      'Finds lines of ordinary text for \"Sites and games\": screenshots, games, visual novels. In \"Comics\" it helps to read dense text (see \"Check the lines\"). Small and fast.';

  @override
  String get modelW2xCunet => 'waifu2x CUNet (level Simple)';

  @override
  String get modelW2xCunetInfo =>
      'A fast neural network that enlarges small text twice before recognition. About 1 s per screenshot page. Licence MIT (nagadomi, waifu2x).';

  @override
  String get modelW2xSwin => 'waifu2x Swin-UNet (level Medium)';

  @override
  String get modelW2xSwinInfo =>
      'Enlarges small text twice before recognition; the best in the experiment on manga screenshots. About 2 s per screenshot page. Licence MIT (nagadomi, waifu2x).';

  @override
  String get modelFatality => 'Fatality Comix (level High)';

  @override
  String get modelFatalityInfo =>
      'Removes print screening and enlarges small text; the best on reduced comic pages but slow (about 15 s per screenshot page). By Twittman, licence CC-BY-NC-SA 4.0: non-commercial use only. Converted to ONNX by this project.';

  @override
  String get downloadNetworkFailed =>
      'Could not download a model: the connection to the model site keeps breaking (4 tries). Check the internet and try again — the download continues where it stopped. If the site cannot be reached, download the files on another computer and add them with \"Import from disk…\" in \"Models\".';

  @override
  String panelHide(String name) {
    return 'Hide: $name';
  }

  @override
  String panelShow(String name) {
    return 'Show: $name';
  }

  @override
  String get panelPages => 'Pages';

  @override
  String get panelTools => 'Tools';

  @override
  String get pageGridOpen => 'All pages over the whole window';

  @override
  String pageGridTitle(String count) {
    return 'All pages ($count)';
  }

  @override
  String pageGridPicked(String count) {
    return 'Ticked: $count';
  }

  @override
  String get pageGridPickAll => 'Tick all';

  @override
  String get pageGridPickNone => 'Untick';

  @override
  String get pageGridClose => 'Close';

  @override
  String get pageGridHint =>
      'A click ticks a page for the steps (Detect, Recognize, Translate…), dragging moves it, a double click opens it. Esc closes.';

  @override
  String get pageGridLocked =>
      'While pages are being translated they cannot be moved.';

  @override
  String get contentKind => 'What you translate';

  @override
  String get contentKindInfo =>
      'Comics: the program looks for speech bubbles and captions. Sites and games: it looks for lines of ordinary text (screenshots, games, visual novels, phone screens).';

  @override
  String get contentComics => 'Comics';

  @override
  String get contentComicsHelp => 'speech bubbles and captions';

  @override
  String get contentScreens => 'Sites and games';

  @override
  String get contentScreensHelp =>
      'lines of ordinary text: screenshots, games, visual novels';

  @override
  String get detectorScreens => 'Text detection (sites and games)';

  @override
  String tinyTextTryHigh(String px) {
    return 'Very small text (lines of about $px px): mistakes are likely. Turn on the High level in \"Settings → Recognition → Preparing small text\" and recognize again, or take a larger screenshot.';
  }

  @override
  String tinyTextLarger(String px) {
    return 'Very small text (lines of about $px px): mistakes are likely even after the neural network. Take a larger screenshot: zoom the page or window in first.';
  }

  @override
  String get chatTitle => 'Exchange with a chat AI';

  @override
  String get chatModeBoth => 'Read and translate';

  @override
  String get chatModeRecognize => 'Read';

  @override
  String get chatModeTranslate => 'Translate';

  @override
  String chatPieces(int count, int pages) {
    return 'Pieces of text: $count, pages: $pages';
  }

  @override
  String get chatNoPieces =>
      'Nothing to send: find the text first (and read it, to translate it).';

  @override
  String get chatSheets => 'Sheets';

  @override
  String get chatGroupingSize => 'as many as fit';

  @override
  String get chatGroupingCount => 'a set number';

  @override
  String get chatPerSheet => 'Pieces on a sheet';

  @override
  String get chatSheetSize => 'Sheet size';

  @override
  String get chatSheetPerPage => 'Each page on new sheets';

  @override
  String get chatContextImage => 'Picture of the page';

  @override
  String get chatContextOff => 'do not send';

  @override
  String get chatContextSeparate => 'as its own picture';

  @override
  String get chatContextOnSheet => 'on the sheet';

  @override
  String get chatGroups => 'Own sheets';

  @override
  String get chatGroupsHint => 'e.g. 1-4, 5-6';

  @override
  String chatGroupsError(String part, int count) {
    return 'Not understood: \"$part\". Number the pieces from 1 to $count, e.g. 1-4, 5-6.';
  }

  @override
  String get chatStep1 => '1. Send to the chat';

  @override
  String get chatStep1Help =>
      '\"Copy for the chat\" (on a phone \"Send to the chat\") gives the chat the instructions and the pictures in one go. Or step by step: copy the pictures and paste them into the chat (Ctrl+V), then the instructions, and send.';

  @override
  String get chatStep1TextHelp =>
      'Copy the instructions with the text, paste them into the chat (Ctrl+V) and send.';

  @override
  String get chatPreparing => 'Preparing the pictures…';

  @override
  String chatExportFailed(String error) {
    return 'Could not prepare the files: $error';
  }

  @override
  String chatCopyPictures(int count) {
    return 'Copy the pictures ($count)';
  }

  @override
  String get chatCopyPrompt => 'Copy the instructions';

  @override
  String get chatCopyOne => 'Copy only this picture';

  @override
  String get chatShowPrompt => 'Instructions for the chat';

  @override
  String get chatOpenFolder => 'Open the folder';

  @override
  String chatCopiedPictures(int count) {
    return 'Pictures copied: $count. Paste them into the chat: Ctrl+V.';
  }

  @override
  String chatCopiedOne(String name) {
    return 'Copied: $name. Paste it into the chat: Ctrl+V.';
  }

  @override
  String get chatCopiedPrompt =>
      'Instructions copied. Paste them into the chat: Ctrl+V.';

  @override
  String get chatCopyText => 'Copy the text';

  @override
  String get chatSheetLayout => 'Bubble layout';

  @override
  String get chatLayoutGrid => 'Grid';

  @override
  String get chatLayoutColumn => 'Column';

  @override
  String get chatLayoutRow => 'Row';

  @override
  String get chatCopyPlain => 'Copy without numbers';

  @override
  String get chatCopiedPlain =>
      'Copied without numbers. Each bubble has its own line.';

  @override
  String get chatPasteOrdered => 'Paste in order';

  @override
  String get chatOrderedHelp =>
      'Paste one translated line per bubble. Check the pairs before inserting. Existing answers for these bubbles are replaced.';

  @override
  String chatOrderedCount(int lines, int expected) {
    return 'Lines: $lines of $expected';
  }

  @override
  String get chatOrderedMissing => 'No translation';

  @override
  String get chatOrderedInsert => 'Insert into answer';

  @override
  String get chatCopiedText =>
      'Text copied (only the lines with labels). Paste it into the chat: Ctrl+V.';

  @override
  String chatPagesAll(int count) {
    return 'All pages ($count)';
  }

  @override
  String chatPageOnly(int page, int count) {
    return 'Page $page ($count)';
  }

  @override
  String chatPicturePages(String pages) {
    return 'p. $pages';
  }

  @override
  String chatClipboardOffer(int found, int total) {
    return 'The clipboard has a chat answer: $found of $total. Paste it?';
  }

  @override
  String get chatClipboardPaste => 'Paste';

  @override
  String get glossaryMenu => 'Names and words…';

  @override
  String get glossaryTitle => 'Names and words';

  @override
  String glossaryButton(int count) {
    return 'Glossary ($count)';
  }

  @override
  String get glossaryHelp =>
      'How to translate the names and words of this project. One line, one word: Kai --> Кай. Any other line is a note on the translation (for example: \"Leave senpai as it is\", \"The heroes are on first-name terms\"). Lines starting with # are your own remarks and go nowhere.\n\nThe glossary is kept in the project. It goes into the instructions for the chat (only the words in the text) and to translators over the network (OpenRouter and others); the offline translator does not use it. The chat may suggest new names: one button in the exchange window adds them.';

  @override
  String get glossaryHint =>
      'Kai --> Кай\nSenpai --> семпай\nThe heroes are on first-name terms.';

  @override
  String glossaryCounts(int words, int notes) {
    return 'Words: $words, notes: $notes';
  }

  @override
  String get glossaryLoad => 'Load from txt…';

  @override
  String get glossarySave => 'Save to txt…';

  @override
  String glossarySaved(String path) {
    return 'Saved: $path';
  }

  @override
  String get textExportMenu => 'Export text…';

  @override
  String get textExportTitle => 'Export text';

  @override
  String get textExportHelp =>
      'The dialogues of the pages as plain text: the originals, the translations or both. Keep them, or attach them to a chat as context. The labels are the same as in the exchange with a chat (ALL.txt).';

  @override
  String textExportAllPages(String count) {
    return 'Empty: all pages ($count)';
  }

  @override
  String textExportSomePages(String count) {
    return 'Pages: $count';
  }

  @override
  String get textExportWhat => 'What:';

  @override
  String get textExportOriginal => 'Original';

  @override
  String get textExportTranslation => 'Translation';

  @override
  String get textExportBoth => 'Both';

  @override
  String get textExportTwoFiles =>
      'Two files: …_original.txt and …_translation.txt (you will choose a folder).';

  @override
  String get textExportLabels => 'Labels before the lines: [01-003]';

  @override
  String get textExportSpeakers => 'Who speaks: [m] [f] [n]';

  @override
  String get textExportHeadings => 'Page headings';

  @override
  String get textExportHeading => 'Heading';

  @override
  String textExportHeadingHelp(String number, String name) {
    return '$number is the number of the page, $name the name of its file. For example: --- $number ---';
  }

  @override
  String get textExportPage => 'Page';

  @override
  String get textExportPreview => 'How it looks';

  @override
  String get textExportEmpty => '(no text)';

  @override
  String get textExportCopy => 'Copy';

  @override
  String get textExportCopyShown => 'Copy the shown one';

  @override
  String get textExportCopied => 'Copied. Paste it with Ctrl+V.';

  @override
  String get textExportSave => 'Save…';

  @override
  String textExportSaved(String paths) {
    return 'Saved:\n$paths';
  }

  @override
  String get textExportCopyRequest => 'Copy with a request to translate';

  @override
  String textExportCopiedRequest(String language) {
    return 'Copied: a request to translate into $language and the original with labels. Paste it into a chat: Ctrl+V. The chat\'s answer goes into \"Load text…\".';
  }

  @override
  String get textImportMenu => 'Load text…';

  @override
  String get textImportTitle => 'Load text';

  @override
  String get textImportHelp =>
      'Paste a chat\'s answer to the exported text, or open a txt file. Lines find their bubbles by the labels [02-003]; bubbles without an answer stay as they are. A label is the number of the page and of the bubble now: if pages were moved or frames removed after the export, check the list \"What changes\".';

  @override
  String get textImportTarget => 'Into:';

  @override
  String get textImportToTranslation => 'Translation';

  @override
  String get textImportToOriginal => 'Recognized text';

  @override
  String get textImportArrowHint =>
      'A line \"original --> translation\" fills both the text and the translation.';

  @override
  String get textImportAnswer => 'The chat\'s answer or the text of a file';

  @override
  String get textImportPaste => 'Paste from the clipboard';

  @override
  String get textImportOpen => 'Open txt…';

  @override
  String get textImportChanges => 'What changes';

  @override
  String textImportSummary(String answered, String changed, String missing) {
    return 'Answers: $answered. Bubbles to change: $changed. Without an answer: $missing (they stay as they are).';
  }

  @override
  String textImportUnknown(String labels) {
    return 'No such bubbles: $labels';
  }

  @override
  String get textImportNoLabels =>
      'The text has no labels like [01-003]. Export the text with \"Labels before the lines\" and ask the chat to keep the labels.';

  @override
  String get textImportNothing =>
      'Nothing changes: it is all as in the bubbles.';

  @override
  String get textImportEmpty =>
      'Paste the text here: what changes will show up.';

  @override
  String get textImportApply => 'Apply';

  @override
  String textImportApplied(String count) {
    return 'Bubbles changed: $count. Undo: Ctrl+Z.';
  }

  @override
  String get findInsidePicked => 'Find blocks inside each picked one';

  @override
  String get keyCopyLook => 'Copy the look of the selected bubble';

  @override
  String get keyPasteLook =>
      'Paste the look into the selected bubbles (the parts ticked in \"Apply to others…\")';

  @override
  String lookCopied(String number) {
    return 'The look of bubble $number is copied. Ctrl+Shift+V puts it into the selected bubbles.';
  }

  @override
  String get lookNothingCopied =>
      'Copy the look of a bubble first: Ctrl+Shift+C.';

  @override
  String lookPasted(String count) {
    return 'Look pasted into $count bubbles. Undo: Ctrl+Z.';
  }

  @override
  String get lookMixed => 'differ';

  @override
  String get mergePicked => 'Merge into one bubble';

  @override
  String get autoLookButton => 'Auto…';

  @override
  String get autoLookMenu => 'Auto look from the original…';

  @override
  String get autoLookTitle => 'Auto look from the original';

  @override
  String get autoLookHelp =>
      'The program looks at the original letters: it picks the closest font, sets the size as in the original, and turns the colour, bold, italic and outline back to automatic, which follow the original (bold, italic and outline when \"Look as in the original\" is on in the settings). Bubbles whose original letters are not measured (very small text, or read through a chat without measuring) keep their font and size.';

  @override
  String get autoLookColours =>
      'Colour, bold, italic, outline from the original';

  @override
  String get autoLookEach => 'Each bubble its own font';

  @override
  String get autoLookOne => 'One font for all';

  @override
  String autoLookThisBubble(String number) {
    return 'This bubble ($number)';
  }

  @override
  String get autoLookWorking => 'Choosing the look…';

  @override
  String autoLookDone(String count) {
    return 'Look changed in $count bubbles. Undo: Ctrl+Z.';
  }

  @override
  String autoLookUnmeasured(String count) {
    return 'Without measured original letters (font and size kept): $count.';
  }

  @override
  String get pickArea => 'Pick every bubble inside the rectangle';

  @override
  String get mousePickArea => 'Shift + drag over an empty place';

  @override
  String get pickAllBlocks => 'Pick every bubble of the page';

  @override
  String get pickHint =>
      'Several bubbles at once: Ctrl+click adds or removes a bubble, Shift+click takes all of them up to it (on the page and in this list).';

  @override
  String pickedCount(String count) {
    return 'Bubbles picked: $count';
  }

  @override
  String pickedHelp(String number) {
    return 'Everything below changes in all the picked bubbles at once. The look shown is the one of bubble $number.';
  }

  @override
  String get recognizePicked => 'Recognize the picked ones again';

  @override
  String get translatePicked => 'Translate the picked ones again';

  @override
  String get deletePicked => 'Delete the picked boxes (Delete)';

  @override
  String get unpick => 'Drop the picks (Esc)';

  @override
  String get lookApply => 'Apply to others…';

  @override
  String lookApplyTitle(String number) {
    return 'The look of bubble $number for other bubbles';
  }

  @override
  String get lookApplyWhat => 'What goes';

  @override
  String get lookApplyWhere => 'Where';

  @override
  String get lookApplyNote =>
      'The text box, the turn by default and the styled words stay each bubble\'s own.';

  @override
  String lookScopePicked(String count) {
    return 'The picked bubbles ($count)';
  }

  @override
  String lookScopePage(String count) {
    return 'All bubbles of this page ($count)';
  }

  @override
  String lookScopePickedPages(String count) {
    return 'All bubbles of the picked pages ($count)';
  }

  @override
  String lookScopeAll(String count) {
    return 'All bubbles of all pages ($count)';
  }

  @override
  String lookApplyDone(String count) {
    return 'Look changed in $count bubbles. Undo: Ctrl+Z (for each page).';
  }

  @override
  String get lookPartEmphasis => 'Bold, italic, underline';

  @override
  String get lookPartFit => 'Hyphens and the bubble\'s shape';

  @override
  String get lookPartSize => 'Size (own or as in the original)';

  @override
  String textImportFileError(String error) {
    return 'Could not read the file: $error';
  }

  @override
  String get glossaryApply => 'Done';

  @override
  String get chatNewTerms =>
      'The chat suggests for the glossary (names; how the characters address each other):';

  @override
  String get chatNewTermsAdd => 'Add to the glossary';

  @override
  String chatNewTermsAdded(int count) {
    return 'Added to the glossary: $count';
  }

  @override
  String get chatStyles => 'Style of the translation:';

  @override
  String get chatStylesOwn => 'Own styles and instructions';

  @override
  String get styleNone => 'No style';

  @override
  String get styleLiteral => 'Close to the original';

  @override
  String get styleLively => 'Lively, spoken';

  @override
  String get styleSoften => 'Soften rude words';

  @override
  String get styleKeepSwearing => 'Rude words as strong';

  @override
  String get styleHonorifics => 'Keep -san/-kun';

  @override
  String get styleOwn => 'Own style';

  @override
  String get chatStylesTitle => 'Styles of translation';

  @override
  String get chatStylesHelp =>
      'The chosen styles go into the instructions for the chat and to translators over the network (OpenRouter and others). An own style: the name is for the list, and what to ask is in English (chats follow it best).';

  @override
  String get chatOwnStyleName => 'Name';

  @override
  String get chatOwnStyleText => 'What to ask (in English)';

  @override
  String get chatOwnStyleAdd => 'Add a style of your own';

  @override
  String get chatOwnStyleDelete => 'Delete the style';

  @override
  String get chatSharedTexts => 'One text for every mode';

  @override
  String get chatSharedTextsHelp =>
      'What you wrote into the txt files stays when the mode changes: \"Recognize\", \"Translate\" and \"Recognize and translate\" work with the same files. Off: each mode gets fresh templates of its own.';

  @override
  String get speakerLabel => 'Who speaks';

  @override
  String get speakerInfo =>
      'Helps the translation pick the grammatical gender (in Russian, \"я пришёл\" or \"я пришла\"). The tag goes to the chat and to translators over the network (OpenRouter and others); the offline translator does not use it.\n\nIn the exchange txt files the tag stands after the label: [01-003] [f] … — it can be changed there too: [m] a man, [f] a woman, [n] no gender, [-] none.';

  @override
  String get speakerMale => 'M';

  @override
  String get speakerFemale => 'F';

  @override
  String get speakerNeuter => 'N';

  @override
  String get speakerNoneTip => 'Not told';

  @override
  String get speakerMaleTip => 'A man';

  @override
  String get speakerFemaleTip => 'A woman';

  @override
  String get speakerNeuterTip => 'No gender: a thing, a crowd, a narrator';

  @override
  String get chatAnswerFromClipboard => 'Offer the answer from the clipboard';

  @override
  String get chatAnswerFromClipboardHelp =>
      'Back in the exchange window with a chat answer (lines with labels) in the clipboard, the program offers to paste it.';

  @override
  String get chatCopyFailed =>
      'Could not copy: another program holds the clipboard. Try again, or open the folder and drag the files into the chat.';

  @override
  String get chatStep2 => '2. Paste the chat\'s answer';

  @override
  String get chatAnswerHint => '[01-003] text';

  @override
  String get chatAnswerHintBoth => '[01-003] I\'M LATE! --> Я ОПОЗДАЛ!';

  @override
  String get chatPaste => 'Paste';

  @override
  String get chatFromFiles => 'Take from the txt files';

  @override
  String chatFromFilesInfoTranslate(String separator) {
    return 'Takes the answer from the txt files of the exchange folder (Open the folder, below). The files are the same in every mode and show what the bubbles have now:\nALL.txt: [01-001] text $separator translation\nALL_original.txt: the text alone, ALL_translation.txt: the translation alone; page_01.txt… the same by pages.\nChange any lines in any file and save it: what you changed goes into the bubble, lines left as they are change nothing. [f] after a label tells who speaks. You can also replace the whole of ALL.txt with the chat\'s answer.\n\n\"Translate\": add the translation after \"$separator\" in ALL.txt or write it into ALL_translation.txt.';
  }

  @override
  String chatFromFilesInfoRecognize(String separator) {
    return 'Takes the answer from the txt files of the exchange folder (Open the folder, below). The files are the same in every mode and show what the bubbles have now:\nALL.txt: [01-001] text $separator translation\nALL_original.txt: the text alone, ALL_translation.txt: the translation alone; page_01.txt… the same by pages.\nChange any lines in any file and save it: what you changed goes into the bubble, lines left as they are change nothing. [f] after a label tells who speaks. You can also replace the whole of ALL.txt with the chat\'s answer.\n\n\"Recognize\": write or correct the text from the picture, before \"$separator\" in ALL.txt or in ALL_original.txt. A translation may come along too.';
  }

  @override
  String chatFromFilesInfoBoth(String separator) {
    return 'Takes the answer from the txt files of the exchange folder (Open the folder, below). The files are the same in every mode and show what the bubbles have now:\nALL.txt: [01-001] text $separator translation\nALL_original.txt: the text alone, ALL_translation.txt: the translation alone; page_01.txt… the same by pages.\nChange any lines in any file and save it: what you changed goes into the bubble, lines left as they are change nothing. [f] after a label tells who speaks. You can also replace the whole of ALL.txt with the chat\'s answer.\n\n\"Recognize and translate\": both the text from the picture and the translation, in ALL.txt with \"$separator\" between them, or apart in ALL_original.txt and ALL_translation.txt.';
  }

  @override
  String get chatSheetPerPageOn =>
      '\"Each page on a new sheet\" is on: the sheets show the bubbles of one page only.';

  @override
  String get chatPromptAllPages =>
      'The instructions still have the bubbles of all pages: they were changed by hand or come from an earlier exchange.';

  @override
  String chatUntranslated(String labels) {
    return 'The chat seems to have left these untranslated: $labels';
  }

  @override
  String get chatUntranslatedAsk => 'Ask again';

  @override
  String chatTooLong(String labels) {
    return 'Too long for the bubble (the letters would be the smallest): $labels';
  }

  @override
  String chatAskShorter(int count) {
    return 'Ask for shorter ones ($count)';
  }

  @override
  String get chatCheckFit => 'Check that translations fit';

  @override
  String get chatCheckFitHelp =>
      'After an answer is pasted, the app tries the translations in their bubbles and offers to ask the chat to shorten those too long.';

  @override
  String get chatPreset => 'Instructions preset';

  @override
  String get chatPresetStandard => 'Standard';

  @override
  String get chatPresetOwn => 'Own (no name)';

  @override
  String get chatPresetSave => 'Save as a preset…';

  @override
  String get chatPresetDelete => 'Delete the preset';

  @override
  String get chatPresetName => 'Preset name';

  @override
  String get chatPresetNameHelp => 'The same name replaces that preset.';

  @override
  String get chatAnswerMarks => 'Take off around the answer';

  @override
  String get chatAnswerMarksHelp =>
      'Separated by spaces. Taken off only when it stands both at the start and at the end of an original or a translation; the end is found by itself (« → »). A lone * stays: the chat stresses a word with it.';

  @override
  String get chatAnswerMarksDefault => 'Back to the standard ones';

  @override
  String chatFoundInPart(int found, int total) {
    return 'Answers found in this part: $found of $total';
  }

  @override
  String get chatPartPages => 'Pages at a time';

  @override
  String get chatPartAll => 'all';

  @override
  String chatPartOf(int part, int parts, String pages) {
    return 'Part $part of $parts · pages $pages';
  }

  @override
  String get chatPartHelp =>
      '\"Next\" keeps the answers of this part and shows the next one. \"Apply\" writes the answers of all parts.';

  @override
  String get chatPartPick => 'Go to a part';

  @override
  String chatPartItem(int part, String pages, int answered, int total) {
    return 'Part $part · pages $pages · answers $answered of $total';
  }

  @override
  String get chatGalleryParts => 'All parts';

  @override
  String get chatPartsViewHelp =>
      'The pictures of every part, to look at. Copying and answering are in the part itself (the list of parts over the window).';

  @override
  String chatPartsPrepare(int count) {
    return 'Prepare the other parts ($count)';
  }

  @override
  String get chatPartShown => 'open now';

  @override
  String get chatPartNotPrepared =>
      'Not prepared yet: its pictures come when you go to it or with \"Prepare the other parts\".';

  @override
  String get chatPartBack => 'Back';

  @override
  String get chatPartNext => 'Next';

  @override
  String chatRequestSize(int pieces, int chars) {
    return 'In this request: $pieces bubbles, $chars characters of instructions';
  }

  @override
  String chatRequestBig(int size) {
    return 'A big request: chats skip bubbles in long answers. Better send it in parts of $size pages.';
  }

  @override
  String get chatRequestSplit => 'Send in parts';

  @override
  String chatFoundOnPage(int page, int found, int total) {
    return 'Answers found on page $page: $found of $total';
  }

  @override
  String get chatOpenTxt => 'Open a txt file…';

  @override
  String chatFound(int found, int total) {
    return 'Answers found: $found of $total';
  }

  @override
  String chatFromFilesNote(String files) {
    return 'From the files: $files';
  }

  @override
  String chatMissing(String labels) {
    return 'No answer: $labels';
  }

  @override
  String chatAccepted(int count, int total) {
    return 'Taken from earlier answers: $count of $total';
  }

  @override
  String get chatAskAgain => 'Ask again';

  @override
  String get chatAskAgainInfo =>
      'The chat answered every bubble, but some badly (a wrong translation, a misread picture)? Write their labels here, with commas: 01-002, 03-005. The button next to it prepares a short request for them only: their pictures and instructions. Send it to the same chat and paste its answer: the new answer replaces the old one of these bubbles, the answers of the other bubbles stay. Bubbles with no answer at all are added by themselves.';

  @override
  String chatAskAgainWrong(String part) {
    return 'Not a label: “$part”';
  }

  @override
  String chatAskAgainUnknown(String labels) {
    return 'These were not sent: $labels';
  }

  @override
  String chatResendMissing(int count) {
    return 'Send the missing ones ($count)';
  }

  @override
  String chatResendAgain(int count) {
    return 'Ask again ($count)';
  }

  @override
  String chatResendBoth(int count) {
    return 'Send the missing ones and ask again ($count)';
  }

  @override
  String chatRoundBanner(int count, String labels) {
    return 'Another round: bubbles — $count ($labels). The pictures and instructions here are for them only; paste the chat\'s answer on the right.';
  }

  @override
  String get chatRoundBack => 'Back to the whole exchange';

  @override
  String chatUnchanged(int count) {
    return 'Unchanged (as the bubbles are now): $count';
  }

  @override
  String chatUnknown(String labels) {
    return 'Not sent (left out): $labels';
  }

  @override
  String chatNoArrow(String sep, String labels) {
    return 'Without \"$sep\" (all taken as the translation): $labels';
  }

  @override
  String chatRepeated(String labels) {
    return 'Answered twice (the first one counts): $labels';
  }

  @override
  String get chatApply => 'Apply';

  @override
  String get chatApplyContinue => 'Apply and go on';

  @override
  String chatApplied(int count) {
    return 'Pieces filled in: $count';
  }

  @override
  String chatLost(String labels) {
    return 'Not found on the page any more (boxes removed?): $labels';
  }

  @override
  String get chatButton => 'Chat';

  @override
  String get chatButtonHelp =>
      'Read and translate with ChatGPT, Gemini, Claude… by hand, for the selected pages';

  @override
  String get chatMenuBoth => 'Read and translate through a chat…';

  @override
  String get chatMenuRecognize => 'Read through a chat…';

  @override
  String get chatMenuTranslate => 'Translate through a chat…';

  @override
  String get chatMenuFolder => 'Open an earlier exchange…';

  @override
  String get chatHelpMenu => 'Help on the exchange…';

  @override
  String get chatHelpTooltip => 'Help on the exchange with a chat AI';

  @override
  String get chatHelpSettings => 'Help on the exchange';

  @override
  String get helpTitle => 'Help';

  @override
  String get helpOpenElsewhere => 'Open in another app';

  @override
  String helpOpenFailed(String path) {
    return 'Could not open it in another app. The help file: $path';
  }

  @override
  String helpSaved(String path) {
    return 'Saved: $path';
  }

  @override
  String get chatNotExchangeFolder =>
      'This folder has no exchange.json: it is not an exchange folder.';

  @override
  String get stageExchange => 'Waiting for the chat\'s answer';

  @override
  String get chatSettingsHelp =>
      'The \"Chat\" button on the main screen works with any engines. For \"Translate all\" to open the exchange by itself, choose \"By hand through a chat AI\" as the translator and/or in Recognition.';

  @override
  String get chatTogether => 'Read and translate in one message';

  @override
  String get chatTogetherHelp =>
      'When both go through the chat. Off: first the reading, then a second round with the text to translate.';

  @override
  String get chatPicturesTitle => 'Pictures';

  @override
  String get chatImages => 'What to make';

  @override
  String get chatImagesSheets => 'Sheets (several pieces on a picture)';

  @override
  String get chatImagesCrops => 'A picture for each piece';

  @override
  String get chatImagesBoth => 'Both';

  @override
  String get chatImagesInfo =>
      'Sheets are easier to send: one picture holds many pieces, each with its label above it. Single pictures are named like the labels (01-003.png) and go in folders of a set number.';

  @override
  String get chatGroupingInfo =>
      'As many as fit: a sheet is filled up to its size. A set number: the same number of pieces on each sheet. In the exchange window you can also make your own sheets, e.g. 1-4, 5-6.';

  @override
  String get chatSheetSizePx => 'Sheet size (pixels)';

  @override
  String get chatSheetSizeInfo =>
      'The longest side of a sheet. Chats shrink large pictures, and small letters stop being readable; 1600 works well for most chats.';

  @override
  String get chatContextInfo =>
      'A smaller picture of the whole page with the labelled boxes on it: helps the chat see who speaks and what happens. Also works when only translating.';

  @override
  String get chatCropsPerFolder => 'Pictures in a folder';

  @override
  String get chatAnswerTitle => 'Answer';

  @override
  String get chatTextFiles => 'Text files';

  @override
  String get chatTextFilesAll => 'ALL.txt for all pages';

  @override
  String get chatTextFilesPages => 'A file for each page';

  @override
  String get chatTextFilesBoth => 'Both';

  @override
  String get chatTextFilesInfo =>
      'Files with one line per label in the exchange folder. Paste the chat\'s answer into them and press \"Take from the txt files\": ALL.txt first, then the page files for what is still missing.';

  @override
  String get chatPlaceholder => 'Text for pieces without an answer';

  @override
  String get chatPlaceholderHelp =>
      'Empty: such pieces stay as they are. Something like ⟦empty⟧ makes them easy to find.';

  @override
  String get chatPromptsTitle => 'Instructions for the chat';

  @override
  String chatPromptsHelp(String names) {
    return 'In English: chats follow it best. The program puts the languages, the labels, the text with labels and what you wrote about the comic in place of these words: $names.';
  }

  @override
  String get chatPromptDefault => 'Back to the built-in one';

  @override
  String chatCopySelected(int count) {
    return 'Copy the picked ($count)';
  }

  @override
  String chatSelectedElsewhere(int count) {
    return 'Also picked on other pages: $count (not copied with this page)';
  }

  @override
  String get chatSelectAll => 'Pick all';

  @override
  String get chatSelectNone => 'Pick none';

  @override
  String get chatGalleryOpen => 'Open the pictures large';

  @override
  String get chatGalleryPictures => 'Pictures';

  @override
  String get chatGalleryPieces => 'Pieces and sheets';

  @override
  String get chatPiecesHelp =>
      'All the pieces in order. Click a piece to start a new sheet with it; click again to undo.';

  @override
  String chatGroupsNow(String groups) {
    return 'Sheets: $groups';
  }

  @override
  String get chatGroupsAuto => 'as set above';

  @override
  String get chatGroupsClear => 'Remove all breaks';

  @override
  String get chatGroupsApply => 'Use these sheets';

  @override
  String get chatNewSheetHere => 'A new sheet from here';

  @override
  String chatGroupsNumbers(String first, int count, String last) {
    return '1 = [$first] … $count = [$last]';
  }

  @override
  String get chatPromptChanged =>
      'Instructions for the chat (changed this time)';

  @override
  String get chatPromptUndo => 'Undo my changes';

  @override
  String get chatPromptTemplate => 'Change for good…';

  @override
  String get chatOneField => 'One field';

  @override
  String get chatTwoFields => 'Two fields';

  @override
  String get chatOriginalField => 'Original';

  @override
  String get chatTranslationField => 'Translation';

  @override
  String get chatAnswerHintTranslation => '[01-003] translation';

  @override
  String get chatApart => 'Original and translation as two lists';

  @override
  String get chatApartHelp =>
      'When reading and translating in one message: the chat writes all the originals, then ===, then all the translations; the answer goes into two fields.';

  @override
  String get chatPromptBothApart => 'Read and translate, two lists';

  @override
  String get chatSplitFiles =>
      'Also the original and the translation in files of their own';

  @override
  String get chatSplitFilesHelp =>
      'Besides ALL.txt, ALL_original.txt (the original) and ALL_translation.txt (the translation only) are written, the same for the page files. The answer is taken from whichever file is filled in.';

  @override
  String get chatSeparator => 'Between the original and the translation';

  @override
  String get chatSeparatorHelp =>
      'Any sign, --> by default. It goes into the instructions; the usual arrows are understood as well.';

  @override
  String get textCase => 'Letter case';

  @override
  String get textCaseSource => 'As in the original';

  @override
  String get textCaseUpper => 'ALL CAPITALS';

  @override
  String get textCaseNormal => 'Ordinary letters';

  @override
  String get textCaseInfo =>
      'Letter case of the translation. \"As the translator gave it\" (the default): untouched. \"As in the original\": where the original bubble is in capitals (most comics), so is the translation; elsewhere ordinary letters. \"Ordinary letters\": a translation in capitals becomes ordinary sentences. Or everything in capitals or small letters. For a page or one bubble, use the \"Aa\" button of the Text panel.';

  @override
  String get matchSource => 'Look as in the original';

  @override
  String get matchSourceInfo =>
      'The program looks at the original letters and draws the translation alike: bold where they are clearly heavier than in the page\'s other bubbles, italic where they lean, with an outline of the same colour for captions and sounds over the art. Found when the text is recognized; very small text gets no bold or italic. Turn it off for the same look in every bubble.';

  @override
  String get hyphenate => 'Hyphenation';

  @override
  String get hyphenateInfo =>
      'Long Russian words may be broken by syllables. A break is made only where the text would otherwise have to be clearly smaller.';

  @override
  String get shapeFit => 'Lines follow the bubble';

  @override
  String get shapeFitInfo =>
      'Lines follow the oval of the bubble, as letterers do: shorter at the top and bottom, longer in the middle; one letter size in the bubble. Works when a bubble holds one piece of text. For one bubble, see its look.';

  @override
  String get fontSuggest => 'Suggest a font…';

  @override
  String get fontSuggestTitle => 'Similar fonts';

  @override
  String get fontSuggestHint =>
      'The bubble\'s text is drawn in each font of the set and compared with the original\'s letters. The font never changes by itself: choose one.';

  @override
  String get fontSuggestNoText =>
      'No recognized text on this page: press Recognize first.';

  @override
  String fontSuggestTooSmall(int px, int min) {
    return 'The original letters on this page are too small to find a similar font: about $px pixels, at least $min are needed. Take a larger screenshot (zoom the page or the window in first).';
  }

  @override
  String get fontSuggestUnmeasured =>
      'The original\'s letters cannot be compared here: no text was read, or it is vertical.';

  @override
  String get fontSuggestForAll => 'For all bubbles';

  @override
  String get fontSuggestForBlock => 'For this bubble only';

  @override
  String get fontSuggestOriginal => 'Original';

  @override
  String get caseToggle =>
      'CAPITALS ↔ ordinary letters on this page or the selected pages';

  @override
  String get caseToggleBlock => 'CAPITALS ↔ ordinary letters in this bubble';

  @override
  String get sizeFromSource => 'Size as in the original';

  @override
  String get sizeFromSourcePages =>
      'Letter size as in the original on this page or the selected pages (smaller in a tight bubble)';

  @override
  String get sizeFromSourceUnknown =>
      'The size of the original letters is unknown: press Recognize again.';

  @override
  String get styleResetPages =>
      'Reset the look of the bubbles on this page or the selected pages';

  @override
  String get hyphenateBlock => 'Hyphenation';

  @override
  String get shapeFitBlock => 'Follow the bubble';

  @override
  String get fromSource => 'as in the original';

  @override
  String get textFit => 'Fitting';

  @override
  String get showLookInPanel => 'Show the look in the panel';

  @override
  String get runBigger => 'Larger';

  @override
  String get runSmaller => 'Smaller';

  @override
  String get runClear => 'Clear the look of the selection';

  @override
  String get runHint =>
      'Select a word or sign of the translation for buttons that give it a look of its own.';

  @override
  String get runAsBubble => 'As the bubble';

  @override
  String get outlineNone => 'No outline';

  @override
  String get lookPreset => 'Style';

  @override
  String get lookPresetNone => 'No style';

  @override
  String get lookPresetSave => 'Save the look as a style…';

  @override
  String get lookPresetName => 'Style name';

  @override
  String lookPresetUpdate(String name) {
    return 'Update the style \"$name\" from this bubble';
  }

  @override
  String lookPresetDelete(String name) {
    return 'Delete the style \"$name\"';
  }

  @override
  String get lookPresetHelp =>
      'A style is a set of looks (font, colour, outline, bold…) put on a bubble or a word with one click. Change the style and every bubble and word with it changes.';

  @override
  String get keyPaste => 'Paste pages from the clipboard';

  @override
  String pastedPageName(String time) {
    return 'Pasted $time';
  }

  @override
  String get pasteNothing => 'The clipboard has no picture or files';

  @override
  String get pasteBelow => 'Paste from the clipboard below this page';

  @override
  String get addBelow => 'Add files below this page…';

  @override
  String repeatsTitle(String count) {
    return 'Already added: $count';
  }

  @override
  String get repeatsHint =>
      'The same pictures are among the pages already. Tick the ones to add anyway. The small pictures: the new file and the page already open; click them or \"Compare\" to see both big.';

  @override
  String get repeatsCompare => 'Compare';

  @override
  String get repeatsCompareNew => 'File being added';

  @override
  String repeatsComparePage(String number) {
    return 'Page $number';
  }

  @override
  String get repeatsCompareAdding => 'Also being added';

  @override
  String repeatsSameAs(String number, String name) {
    return 'same as page $number \"$name\"';
  }

  @override
  String repeatsSameAsNew(String name) {
    return 'same as \"$name\" being added';
  }

  @override
  String get repeatsSkipAll => 'Skip all';

  @override
  String repeatsAddPicked(String count) {
    return 'Add ticked ($count)';
  }

  @override
  String get repeatsAddAll => 'Add all anyway';

  @override
  String repeatsLeft(String count) {
    return 'Repeats not added: $count';
  }

  @override
  String get pageSort =>
      'Order of pages (pages can be dragged with the mouse too)';

  @override
  String get pageMoveHandle => 'Move page';

  @override
  String chatPicturesInClipboard(int count) {
    return 'Pictures on the clipboard: $count.';
  }

  @override
  String get chatPictureCopyFailed =>
      'Could not copy the pictures. You can use Send to chat to share them.';

  @override
  String get pageSortNameUp => 'By name: A → Z';

  @override
  String get pageSortNameDown => 'By name: Z → A';

  @override
  String get pageSortDateUp => 'By file date: oldest first';

  @override
  String get pageSortDateDown => 'By file date: newest first';

  @override
  String get pageSortReverse => 'Turn the order round';

  @override
  String get pageSortDone => 'The order of pages changed';

  @override
  String get gridTileSize => 'Size of the pictures';

  @override
  String get pageNumbers => 'Page numbers';

  @override
  String get pageNumbersHint => 'numbers: 1,5-8,10';

  @override
  String get pageNumbersTip =>
      'Pick pages by their numbers, like 1,5-8,10, and press Enter. The steps (Detect, Recognize…), the chat, the export and \"Translate selected\" work on the picked pages.';

  @override
  String pageNumbersWrong(String part, String count) {
    return 'Not a page: \"$part\" (there are $count)';
  }

  @override
  String get pageNumbersPick => 'Pick (Enter)';

  @override
  String translateSelected(String count) {
    return 'Translate selected ($count)';
  }

  @override
  String get translateShort => 'Translate';

  @override
  String translateShortCount(String count) {
    return 'Translate ($count)';
  }

  @override
  String get translateWhich =>
      'What to translate: everything or only the picked pages (remembered)';

  @override
  String get translateAllPages => 'Translate all';

  @override
  String get translateSelectedHint =>
      'Pick pages first: Ctrl+click in the list, numbers like 1,5-8, or ticks in the grid';

  @override
  String get exportNumbers => 'Picked / numbers';

  @override
  String exportNumbersReady(String done, String count) {
    return 'Translated among them: $done of $count; only these are saved';
  }

  @override
  String get exportNames => 'File names';

  @override
  String get exportNamesPages => 'As the pages';

  @override
  String get exportNamesTemplate => 'Name + number';

  @override
  String get exportNamePrefix => 'Name (text before the number)';

  @override
  String get exportNameStart => 'Start at';

  @override
  String get exportNameStartWrong => 'Digits only';

  @override
  String exportNamesExample(String example) {
    return 'You get: $example  (as many digits as written in \"Start at\")';
  }

  @override
  String get keyNavigator => 'Mini view: show or hide';

  @override
  String navigatorToggle(String key) {
    return 'Mini view: the whole page with a frame around what is shown; a click or a drag in it moves the view ($key)';
  }

  @override
  String get settingsAsPanel =>
      'Settings as a panel beside the page: the page stays in sight';

  @override
  String get settingsFullWindow => 'Settings over the whole window';

  @override
  String get settingsView => 'Open the settings';

  @override
  String get settingsViewFull => 'Over the whole window';

  @override
  String get settingsViewPanel => 'As a panel beside the page';

  @override
  String get settingsViewLast => 'As the last time';

  @override
  String get settingsViewHelp =>
      'While the app runs, the settings open as you left them (the button in their title). This is how they open after the app starts.';

  @override
  String removePicked(String count) {
    return 'Remove the picked ($count)…';
  }

  @override
  String removePagesTitle(String count) {
    return 'Remove $count pages from the list?';
  }

  @override
  String get removePagesBody =>
      'The files on disk stay. Ctrl+Z right after brings the pages back, with their translation and edits.';

  @override
  String get removePagesYes => 'Remove';

  @override
  String pagesRemoved(String count) {
    return 'Taken out of the list: $count. Ctrl+Z brings them back.';
  }

  @override
  String get exportRemember => 'Remember these settings';

  @override
  String get exportRememberHelp =>
      'Off: the window opens with the usual settings each time.';

  @override
  String get exportRemovePages => 'Take the exported pages out of the project';

  @override
  String get exportRemovePagesHelp =>
      'The files on disk stay; Ctrl+Z right after brings the pages back.';

  @override
  String exportSavedRemoved(String path, String count) {
    return 'Saved: $path. Taken out of the project: $count (Ctrl+Z brings them back).';
  }

  @override
  String get exportNothingWritten =>
      'Nothing was saved: the pages chosen have no picture of the kind asked for (not cleaned yet, say)';

  @override
  String exportSavedLeftOut(String path, String count) {
    return 'Saved: $path. Left out, with no picture of the kind asked for: $count';
  }

  @override
  String exportSavedRemovedLeft(String path, String removed, String left) {
    return 'Saved: $path. Taken out of the project: $removed (Ctrl+Z brings them back). Left in it, with no picture of the kind asked for: $left';
  }

  @override
  String get findInside => 'Find blocks inside this box (columns, paragraphs)';

  @override
  String get findInsideWhich => 'How to find blocks inside the box';

  @override
  String get findInsideAuto => 'Auto: columns and paragraphs';

  @override
  String get findInsideColumns => 'Columns only';

  @override
  String get findInsideParagraphs => 'Paragraphs only';

  @override
  String get findInsideHint =>
      'You can stretch the box first: text it missed is found too. If the box was recognized, the new blocks are recognized at once.';

  @override
  String get findInsideNone => 'There is one block inside: nothing to split.';

  @override
  String findInsideDone(String count) {
    return 'Blocks found: $count. Undo with Ctrl+Z.';
  }

  @override
  String get appIcon => 'Program icon';

  @override
  String get appIconGreen => 'Green';

  @override
  String get appIconBlue => 'Cat on blue';

  @override
  String get appIconNavy => 'Cat on dark';

  @override
  String get appIconRemove => 'Remove your picture';

  @override
  String get appIconRemoved => 'Your picture is removed.';

  @override
  String get appIconRemovedBack =>
      'Your picture is removed; the green icon is back.';

  @override
  String appIconRemoveFailed(String error) {
    return 'Could not remove the picture: $error';
  }

  @override
  String get appIconCustom => 'Your picture…';

  @override
  String get appIconOther => 'Another picture…';

  @override
  String get appIconHelp =>
      'The window and its taskbar button change at once. The icon of comic_translate.exe itself in its folder always stays green.';

  @override
  String appIconBadPicture(String error) {
    return 'Could not read this picture: $error';
  }

  @override
  String get appIconNotLoaded =>
      'Windows could not load this icon; the window keeps the old one.';

  @override
  String get updateShortcuts => 'Update shortcuts';

  @override
  String get updateShortcutsInfo =>
      'Shortcuts of this program on the desktop, in Start and pinned to the taskbar get the chosen icon. Windows may take a moment to redraw them.';

  @override
  String shortcutsUpdated(int count) {
    return 'Shortcuts updated: $count';
  }

  @override
  String get shortcutsNoneTitle => 'No shortcuts found';

  @override
  String get shortcutsNoneBody =>
      'There are no shortcuts to this copy of the program on the desktop, in Start or on the taskbar. Put one on the desktop?';

  @override
  String get createDesktopShortcut => 'Put on the desktop';

  @override
  String shortcutCreated(String path) {
    return 'Shortcut created: $path';
  }

  @override
  String shortcutsFailed(String error) {
    return 'Could not change the shortcuts: $error';
  }

  @override
  String get toolDraw =>
      'Drawing (D): touch up the picture after cleaning: brush, eraser, original, fill, pipette';

  @override
  String get drawBrush =>
      'Brush: paints the chosen colour. Shift + click: a straight line from the last point';

  @override
  String get drawEraser =>
      'Eraser: takes your strokes back off (the cleaned page shows again)';

  @override
  String get drawOriginal =>
      'Original: brings back the picture as it was before cleaning where you paint (when cleaning took too much)';

  @override
  String get drawFill =>
      'Fill: a click fills a bubble or a patch of one colour with the chosen colour';

  @override
  String get drawPipette =>
      'Pipette: a click takes the colour from the page. In the other modes: Alt + click';

  @override
  String paintColour(String colour) {
    return 'Colour of the brush and the fill ($colour): click to choose';
  }

  @override
  String paintColourHover(String colour) {
    return 'Under the mouse: $colour';
  }

  @override
  String get paintColourHoverNone =>
      'Here the colour under the mouse shows while you pick one (pipette or Alt)';

  @override
  String get paintColourCode => 'Colour code';

  @override
  String get paintColourRecent => 'Used lately';

  @override
  String get fillTolerance =>
      'Fill tolerance: how different shades the fill still takes in';

  @override
  String get fillSpots => 'Spots too';

  @override
  String get fillSpotsHelp =>
      'The fill also covers spots inside what it fills: leftover letters, smudges. Off: only the colour clicked';

  @override
  String get clearPaints => 'Remove every touch-up of this page';

  @override
  String previewToggle(String key) {
    return 'As it will be ($key): the page as export makes it, without boxes and mask. Again: back. Hold O: the original page';
  }

  @override
  String previewOn(String key) {
    return 'As it will be. Back: $key or click here';
  }

  @override
  String get keyDraw => 'Drawing';

  @override
  String get keyPreview => 'As it will be';

  @override
  String get drawArea =>
      'Selection: outline an area (pick the shape on the right). While it is selected, the brush, eraser, original and fill work only inside it; the bar above the page fills it, brings back the original or erases the touch-ups in it. Esc drops it';

  @override
  String get areaLasso =>
      'Lasso: draw the outline by hand with the button held';

  @override
  String get areaPolygon =>
      'By points: click the corners; a click on the first one, a double click or Enter fills. Backspace takes the last corner back, Esc drops it all';

  @override
  String get areaRectangle => 'Rectangle: drag from corner to corner';

  @override
  String get areaEllipse => 'Ellipse: drag across it (good for round bubbles)';

  @override
  String get toolPictures =>
      'Pictures (M): lay a picture (a meme) on the page or into a bubble; drag it, pull a corner (Shift: any shape), Delete removes it';

  @override
  String get keyPictures => 'Pictures';

  @override
  String get pictureFiles => 'Pictures';

  @override
  String pictureUnreadable(String error) {
    return 'Could not read the picture: $error';
  }

  @override
  String get pictureAdd => 'Add a picture…';

  @override
  String get pictureAddHelp =>
      'The picture goes into the middle of the page. Select a bubble first to put it into the bubble. Ctrl+V lays a picture copied in a browser';

  @override
  String pictureAddIntoBubble(String number) {
    return 'The picture goes into bubble $number';
  }

  @override
  String get pictureToShelf => 'Put the selected picture on the shelf';

  @override
  String get pictureRemove => 'Remove the selected picture (Delete)';

  @override
  String get shelf => 'Shelf';

  @override
  String shelfToggle(String count) {
    return 'Shelf: bubbles and pictures put away from one page, to take out on another ($count)';
  }

  @override
  String shelfPutBubbles(String count) {
    return 'Put the selected bubbles here ($count)';
  }

  @override
  String get shelfPutHelp =>
      'The selected bubbles leave the page with their text, translation and look. Ctrl+Z on the page brings them back there';

  @override
  String get shelfEmpty =>
      'Empty. Put a bubble here with the button above, or a picture with the Pictures tool';

  @override
  String get shelfPicture => 'Picture';

  @override
  String get shelfBubbleEmpty => 'Bubble without text';

  @override
  String get shelfTakeHelp => 'Click: onto this page';

  @override
  String get shelfThrow => 'Throw away';

  @override
  String get eraseShapeHelp =>
      'Brush or outline: with an outline, everything inside it is erased or brought back at once';

  @override
  String get eraseShapeBrush => 'Brush';

  @override
  String get pasteNoPicture =>
      'No picture in the clipboard. Copy one (in a browser: right click on it, Copy image) and press Ctrl+V again';

  @override
  String get keyPeekOriginal => 'Peek at the original (hold)';

  @override
  String pictureOpacity(String percent) {
    return 'Opacity of the selected picture: $percent %. Less lets the page show through';
  }

  @override
  String get picturesBack => 'Bring back pictures lost past the page\'s edges';

  @override
  String get pasteboardHelp =>
      'On the desk beside the page: drag it onto the page (any page) to put it there';

  @override
  String get selection => 'Selection';

  @override
  String get selectionFill => 'Fill';

  @override
  String get selectionOriginal => 'Original';

  @override
  String get selectionErase => 'Erase touch-ups';

  @override
  String get selectionDrop => 'Drop (Esc)';

  @override
  String get settingsSearchHint => 'Find a setting (Ctrl+F)';

  @override
  String get settingsSearchOpen => 'Find a setting (Ctrl+F)';

  @override
  String get settingsSearchClear => 'Clear (Esc)';

  @override
  String get settingsSearchNone =>
      'Nothing found. Try another word or just its beginning.';

  @override
  String get settingsSearchSection => 'Section';

  @override
  String settingsSearchCount(int count) {
    return 'Found: $count';
  }

  @override
  String get settingsSets => 'Ready-made sets and templates';

  @override
  String get presetWeak => 'Weak computer';

  @override
  String get presetRecommended => 'Recommended';

  @override
  String get presetHigh => 'High quality';

  @override
  String get presetsHelp =>
      'A ready-made set changes only what loads the computer: how text is read and cleaned. The languages, the translator, the keys and the shortcuts stay.';

  @override
  String presetTitle(String name) {
    return 'The set \"$name\"';
  }

  @override
  String get presetNothing => 'Everything is already so: nothing to change.';

  @override
  String presetLocked(String sections) {
    return 'Not changed, the section is locked: $sections';
  }

  @override
  String get presetApply => 'Apply';

  @override
  String presetApplied(String name) {
    return 'The set \"$name\" is applied';
  }

  @override
  String presetSeconds(int seconds) {
    return '$seconds s';
  }

  @override
  String get templatesTitle => 'My templates';

  @override
  String get templatesNone =>
      'No templates yet. Save your settings to come back to them with one button or to take them to another computer.';

  @override
  String get templateSave => 'Save my settings as a template…';

  @override
  String get templateLoad => 'Load a template from a file…';

  @override
  String get templateName => 'Template name';

  @override
  String templateReplaceAsk(String name) {
    return 'There is a template \"$name\" already. Replace it?';
  }

  @override
  String get templateReplace => 'Replace';

  @override
  String templateSaved(String name) {
    return 'The template \"$name\" is saved';
  }

  @override
  String get templateApply => 'Apply';

  @override
  String get templateExport => 'Save to a file…';

  @override
  String templateDeleteAsk(String name) {
    return 'Delete the template \"$name\"?';
  }

  @override
  String templateApplyTitle(String name) {
    return 'Apply the template \"$name\"?';
  }

  @override
  String get templateApplyText =>
      'Every section becomes as in the template. API keys, own servers, the models folder and the graphics card stay.';

  @override
  String templateApplyLocked(String sections) {
    return 'Locked: $sections. How to apply the template?';
  }

  @override
  String get templateApplyUnlocked => 'Only the unlocked sections';

  @override
  String get templateApplyAll => 'Entirely (the locks as in the template too)';

  @override
  String templateApplied(String name) {
    return 'The template \"$name\" is applied';
  }

  @override
  String get templateBadFile => 'This is not a settings template file.';

  @override
  String templateExported(String path) {
    return 'The template is saved: $path';
  }

  @override
  String get templatesPrivacy =>
      'API keys, own servers, recent projects and the models folder are not put into a template.';

  @override
  String get sectionLock =>
      'Lock: ready-made sets and templates will not change this section';

  @override
  String get sectionUnlock =>
      'The section is locked: sets and templates do not change it. Click to unlock';

  @override
  String get sectionLocked => 'Locked';

  @override
  String get usageKeyRemoved => 'a deleted key';

  @override
  String switchKeyContinue(String key) {
    return 'Go on with \"$key\"';
  }

  @override
  String get modelOpusBigEnRu =>
      'Offline translation English → Russian, big model (OPUS-MT tc-big)';

  @override
  String get modelOpusBigRuEn =>
      'Offline translation Russian → English, big model (OPUS-MT tc-big)';

  @override
  String get modelIndex2b => 'Offline translation Medium (Index-Translate-2B)';

  @override
  String get modelIndex9b => 'Offline translation High (Index-Translate-9B)';

  @override
  String get indexVisionOcr =>
      'Read images with Index-Translate (experimental)';

  @override
  String get indexVisionOcrHelp =>
      'English, Japanese, Korean and Chinese. High sends doubtful blocks to Index-Translate-9B. Ultra sends every block to Index-Translate-35B. The models return the original text. The app offers to download the matching image encoder when needed.';

  @override
  String get indexVisionOcrUnavailable =>
      'Index-Translate for this level needs more RAM or a supported device. This device uses the PaddleOCR-VL settings for this level.';

  @override
  String get modelIndexVision9b => 'Image encoder for Index-Translate-9B';

  @override
  String get modelIndexVision35b => 'Image encoder for Index-Translate-35B-A3B';

  @override
  String get modelIndexVisionInfo =>
      'The mmproj file for local image recognition. Also needs the matching Index-Translate model.';

  @override
  String get modelIndex35b =>
      'Offline translation Ultra (Index-Translate-35B-A3B, about 23 GB of memory)';

  @override
  String get modelIndexInfo =>
      'The bilibili Index-Translate translation network for llama.cpp: translates on this computer, no internet, 150 languages, follows the glossary and notes. Live speech reads more naturally than with OPUS-MT. Licence Apache-2.0.';

  @override
  String get modelOpusBigInfo =>
      'The \"High\" level of the offline translator: noticeably more accurate than the usual model, about 1.7 times slower (about 0.7 s per bubble on a weak laptop). Converted to ONNX by this project from the Helsinki-NLP models; licence CC-BY 4.0.';

  @override
  String get dictTitle => 'Dictionary (English → Russian)';

  @override
  String get dictMenu => 'Dictionary (English → Russian)…';

  @override
  String get dictLookUp =>
      'Look up in the dictionary: select a word or phrase in the original first';

  @override
  String get dictContextMenu => 'In the dictionary';

  @override
  String get dictSearchHint => 'An English word or phrase';

  @override
  String get dictEmpty =>
      'Type an English word or phrase, e.g. gave up. In the \"Text\" panel, select a word in the original and press the book button.';

  @override
  String dictNotFound(String query) {
    return '\"$query\" is not in the dictionary.';
  }

  @override
  String get dictSimilar => 'Words starting the same way:';

  @override
  String get dictTranslateOffline => 'Translate offline';

  @override
  String get dictNoOfflineModel =>
      'The offline translator is not downloaded (Settings → Models).';

  @override
  String dictNotDownloaded(String size) {
    return 'The dictionary is not downloaded yet. It works without the internet and takes $size. Source: Wiktionary (CC-BY-SA 4.0).';
  }

  @override
  String get dictDownload => 'Download the dictionary';

  @override
  String dictBroken(String error) {
    return 'The dictionary file cannot be read: $error. Delete it in Settings → Models and download again.';
  }

  @override
  String get dictAddHint =>
      'Click a Russian word to put it into the project\'s names and words.';

  @override
  String get dictAddTip => 'Add to names and words';

  @override
  String dictAdded(String term, String word) {
    return 'Added to names and words: $term → $word';
  }

  @override
  String dictAlreadyThere(String term) {
    return '\"$term\" is in the names and words already';
  }

  @override
  String dictEnglish(int count) {
    return 'In English ($count)';
  }

  @override
  String get dictOnlyEnglish =>
      'Only English explanations (turned off in Settings → Translator).';

  @override
  String dictPos(String pos) {
    String _temp0 = intl.Intl.selectLogic(pos, {
      'noun': 'noun',
      'verb': 'verb',
      'adj': 'adjective',
      'adv': 'adverb',
      'intj': 'interjection',
      'phrase': 'phrase',
      'name': 'name',
      'prep': 'preposition',
      'pron': 'pronoun',
      'conj': 'conjunction',
      'num': 'numeral',
      'det': 'determiner',
      'particle': 'particle',
      'contraction': 'contraction',
      'abbrev': 'abbreviation',
      'prefix': 'prefix',
      'suffix': 'suffix',
      'prep_phrase': 'phrase',
      'proverb': 'proverb',
      'other': '?',
    });
    return '$_temp0';
  }

  @override
  String get dictShowEnglish => 'Show English explanations in the dictionary';

  @override
  String get dictShowEnglishHelp =>
      'Folded; they open by themselves when a word has no Russian translation.';

  @override
  String get dictInfo =>
      'The offline dictionary, English to Russian, from Wiktionary: Russian words by meaning, explanations and examples for 92 thousand words and phrases, English explanations for 345 thousand more, slang and phrases too. Open it with the book button at a bubble in the \"Text\" panel (select a word in the original first) or from the Chat menu. A Russian word clicked goes into the names and words of the project. Download it in Settings → Models.';

  @override
  String get modelDictEnRu => 'Dictionary English → Russian (Wiktionary)';

  @override
  String get modelDictEnRuInfo =>
      'The offline dictionary: Russian words, explanations and examples for 92 thousand English words and phrases, English explanations for 345 thousand more, slang and phrases too. Built by this project from Wiktionary (kaikki.org / wiktextract); licence CC-BY-SA 4.0.';

  @override
  String get glossarySearch => 'Search';

  @override
  String get glossaryAsList => 'As a list';

  @override
  String get glossaryAsText => 'As text';

  @override
  String get glossaryDeleteLine => 'Delete the line';

  @override
  String get glossaryNothing => 'Nothing found';

  @override
  String get glossaryEmptyList =>
      'Empty. Add lines in \"As text\" or from the dictionary.';

  @override
  String get screenTool => 'Screen Translator';

  @override
  String get screenToolHelp =>
      'Translates games, sites and programs right over the screen: a ball at the screen\'s edge, areas to translate once or to watch.';

  @override
  String get screenOnce => 'Once';

  @override
  String get screenOnceHelp =>
      'Draw a frame around text: its translation appears over it (Alt+Q). Esc cancels.';

  @override
  String get screenWatch => 'Watch';

  @override
  String get screenWatchHelp =>
      'Draw a frame: the translation is renewed whenever the text in it changes (Alt+W).';

  @override
  String get screenWhole => 'Whole screen';

  @override
  String get screenWholeHelp => 'Translate everything on this monitor once.';

  @override
  String get screenAgain => 'Again';

  @override
  String get screenAgainHelp =>
      'Every frame read again now (watched ones too); the one-time frames taken away come back (Alt+R).';

  @override
  String get screenOriginal => 'Original';

  @override
  String get screenOriginalHelp =>
      'Hide the translations to see the original; press again to show them.';

  @override
  String get screenPause => 'Pause';

  @override
  String get screenResume => 'Resume';

  @override
  String get screenClear => 'Clear all';

  @override
  String get screenClearHelp => 'Remove every frame and translation (Alt+X).';

  @override
  String get screenBack => 'Turn off';

  @override
  String get screenCollapse => 'Fold into the ball';

  @override
  String get screenLookPlate => 'Quick plate 1';

  @override
  String get screenLookInPlace => 'In place';

  @override
  String get screenLookHelp =>
      'A plate of your colours over the original (dark, light or your own), or a plate of the background\'s colour \"in place\". The translations on the screen change at once.';

  @override
  String get screenChooseHint =>
      'Draw a frame around the text with the mouse. Esc or right click cancels.';

  @override
  String get screenNoAreas => 'No frames yet. Press \"Once\" or \"Watch\".';

  @override
  String get screenReading => 'Reading…';

  @override
  String get screenNothing => 'No text found';

  @override
  String screenFailed(String error) {
    return 'Failed: $error';
  }

  @override
  String screenTranslator(String name) {
    return 'Translator: $name';
  }

  @override
  String get screenWatching => 'Watching';

  @override
  String get screenRemoveArea => 'Remove this frame';

  @override
  String get screenOnlyWindows =>
      'The Screen Translator works on Windows and Android only for now.';

  @override
  String screenStartFailed(String error) {
    return 'The Screen Translator could not start: $error';
  }

  @override
  String get settingsScreen => 'Screen Translator';

  @override
  String get screenSettingsIntro =>
      'Translates games, sites and programs over the screen: a ball at the screen\'s edge, frames to translate once or to watch. Text is found and read here as for \"Sites and games\".';

  @override
  String get screenStart => 'Start the Screen Translator';

  @override
  String get screenTranslatorLabel => 'Translator of the screen';

  @override
  String screenTranslatorSame(String name) {
    return 'As in the program ($name)';
  }

  @override
  String get screenTranslatorHelp =>
      'Offline on the screen always works at \"Low\", quick: translations come sooner and no big model is downloaded.';

  @override
  String get screenLook => 'How translations look';

  @override
  String get screenWatchEvery => 'A watched frame looks at the screen';

  @override
  String get screenEvery300 => '3 times a second';

  @override
  String get screenEvery500 => 'twice a second';

  @override
  String get screenEvery1000 => 'once a second';

  @override
  String get screenEvery2000 => 'every 2 seconds';

  @override
  String get screenWatchHelp2 =>
      'More often: translations follow sooner, the processor works more. 0.5 s suits games; videos with subtitles 0.3 s.';

  @override
  String get screenHotKeys => 'Hot keys';

  @override
  String get screenHotKeysHelp =>
      'Keys that work in any program while the Screen Translator is on; each can be changed below.';

  @override
  String get screenShowInShots =>
      'Translations are seen in screen pictures and recordings';

  @override
  String get screenShowInShotsHelp =>
      'Turn on when you record a video or take screenshots with the translations. The translations then hide for a moment whenever the program looks at the screen.';

  @override
  String get screenBallRight =>
      'The ball at the right edge (off: the left one)';

  @override
  String get screenSettings => 'Settings';

  @override
  String get screenOffline => 'Offline (quick)';

  @override
  String get screenNeedsApproval =>
      'This translator sends text to the internet and has not been allowed to always. Start the Screen Translator again from the program: it will ask.';

  @override
  String get screenMulti => 'Several frames';

  @override
  String get screenMultiHelp =>
      'Draw frames around several places, then \"Translate\" (Enter); \"Remember\" keeps them as a set to translate with one click later (Alt+E).';

  @override
  String get screenMultiHint =>
      'Draw every frame you need. Enter — translate, Esc — cancel.';

  @override
  String screenFramesCount(int n) {
    return 'Frames: $n';
  }

  @override
  String get screenTranslateNow => 'Translate';

  @override
  String get screenRemember => 'Remember';

  @override
  String get screenWholeFrame => 'Frame as one text';

  @override
  String get screenWholeFrameHelp =>
      'Everything in a frame is one text with one translation over the whole of it (off: each piece of text found in it is translated apart). With “From picture” the picture of the frame goes whole to the model, no text is looked for.';

  @override
  String get screenRememberFrames => 'Remember the frames';

  @override
  String get screenRememberFramesHelp =>
      'Keep the frames on the screen as a set: later they are translated with one click, where they were.';

  @override
  String get screenSets => 'Frame sets';

  @override
  String screenSetName(int n) {
    return 'Set $n';
  }

  @override
  String get screenSetTranslate => 'Translate this set now';

  @override
  String get screenSetShow => 'Show the set\'s frames as outlines';

  @override
  String get screenSetDelete => 'Delete the set';

  @override
  String get settingsSideComics => 'Comics';

  @override
  String get settingsSideScreen => 'Screen';

  @override
  String get screenPartMain => 'Main';

  @override
  String get screenPartRead => 'Reading';

  @override
  String get screenPartKeys => 'Keys and the ball';

  @override
  String screenSendsTo(String host) {
    return 'Sends text to $host';
  }

  @override
  String get screenReadIntro =>
      'How the screen finds and reads text. The engine, model and way of translating here are its own, apart from Comics; the connections of “Own server” and the keys are shared.';

  @override
  String get screenModelReadingHint =>
      'A model by key reads: with \"Read and translate in one request\" (and \"Translation only\") in its settings it also translates on the screen, in one request per frame.';

  @override
  String get screenBallColours => 'The ring of the ball';

  @override
  String get screenBallIdle => 'grey — nothing is going on';

  @override
  String get screenBallBusy => 'blue — reading or translating';

  @override
  String get screenBallWatching => 'green — watching frames';

  @override
  String get screenBallError => 'red — something failed (see the panel)';

  @override
  String get screenSetsIntro =>
      'Frames remembered from the panel (\"Remember the frames\", or \"Remember\" while drawing several): translated again with one click, the outlines show where they are.';

  @override
  String get screenSetsNone => 'No sets yet.';

  @override
  String screenSetFrames(int n, int w) {
    return 'Frames: $n, watched: $w';
  }

  @override
  String get screenBarMove => 'Move this bar to the other edge of the screen';

  @override
  String get screenSizeEach => 'A font size for each piece of text';

  @override
  String get screenSizeEachHelp =>
      'Each piece of text found gets the biggest size that fits its own place, as other screen translators do. Off: the pieces of one paragraph share a size, so a sentence found in pieces does not jump between sizes.';

  @override
  String screenReadingFor(int s) {
    return 'Reading and translating… $s s';
  }

  @override
  String screenReadingLong(int s) {
    return 'Still waiting, $s s: usually the translator\'s server answers slowly. It stops by itself at its time limit (Settings → Translator); × removes the frame.';
  }

  @override
  String get screenHistory => 'History';

  @override
  String get screenHistoryKeep => 'Keep a history';

  @override
  String get screenHistoryKeepHelp =>
      'What the Screen Translator read and translated is kept on this computer only (the last 2000).';

  @override
  String get screenHistorySearch => 'Search the history';

  @override
  String get screenHistoryEmpty => 'Nothing yet.';

  @override
  String get screenHistoryClear => 'Clear the history';

  @override
  String get screenHistoryClearAsk =>
      'Delete the whole history of the Screen Translator? It cannot be undone.';

  @override
  String get screenHistoryCopy => 'Copy the original and the translation';

  @override
  String get screenHistoryCopied => 'Copied';

  @override
  String get cleanupTitle => 'Clean up data';

  @override
  String get cleanupOpen => 'Clean up data…';

  @override
  String get cleanupIntro =>
      'Choose what to delete. Nothing is chosen at first; you will be asked once more.';

  @override
  String get cleanupLogs => 'Logs';

  @override
  String get cleanupRuns => 'Folders of the test mode';

  @override
  String get cleanupReports => 'Bug reports';

  @override
  String get cleanupCache => 'Cache';

  @override
  String get cleanupScreenHistory => 'History of the Screen Translator';

  @override
  String get cleanupTranslatorHistory => 'History of requests to translators';

  @override
  String get cleanupUsage => 'Counted usage of paid services';

  @override
  String get cleanupTemplates => 'My settings templates';

  @override
  String get cleanupFonts => 'My fonts';

  @override
  String get cleanupIcon => 'My program icon';

  @override
  String cleanupKeys(int n) {
    return 'API keys ($n)';
  }

  @override
  String get cleanupKeysHelp =>
      'From the Windows secure storage: they would have to be entered again.';

  @override
  String get cleanupAll => 'Choose everything (as when uninstalling)';

  @override
  String cleanupNext(String size) {
    return 'Delete… ($size)';
  }

  @override
  String get cleanupNothing => 'The program keeps nothing to clean up.';

  @override
  String get cleanupSureTitle => 'Delete for good?';

  @override
  String cleanupSure(int n, String size) {
    return '$n parts, $size. This cannot be undone:';
  }

  @override
  String get cleanupDelete => 'Delete';

  @override
  String cleanupDone(String size) {
    return 'Deleted: $size. Files in use now (today\'s log) stay.';
  }

  @override
  String get screenProgramOpen => 'Open the program';

  @override
  String get screenProgramOpenHelp =>
      'The program window opens; the Screen Translator keeps working (the ball and the translations stay on the screen).';

  @override
  String get screenProgramHide =>
      'Hide the program window (the Screen Translator stays)';

  @override
  String get screenProgramHideShort => 'Hide the program';

  @override
  String get screenArea => 'Area';

  @override
  String get screenProgram => 'Program';

  @override
  String get screenTurnOff => 'Turn the Screen Translator off';

  @override
  String get screenTurnOffHelp =>
      'The ball and the translations go away; the program window stays as it is.';

  @override
  String get screenBallTips =>
      'Click the ball — this menu; double click — the whole screen; hold — the original while held; drag — move it.';

  @override
  String get screenTranslatorSwitch =>
      'Click to switch the screen\'s translator.';

  @override
  String get screenLookSwitch =>
      'Click to switch: dark plate or a plate of the background\'s colour.';

  @override
  String get screenReport => 'Report a problem (bug report)';

  @override
  String get screenPlateRow => 'Plate';

  @override
  String get screenLookLight => 'Quick plate 2';

  @override
  String get screenLookHelpInPlace =>
      'In place: a plate of the background\'s colour';

  @override
  String get screenLookMine => 'My colours';

  @override
  String screenTextSizeRow(String size) {
    return 'Text: $size';
  }

  @override
  String get screenTextSmaller =>
      'Smaller text (also: the wheel over a translation window)';

  @override
  String get screenTextLarger => 'Larger text';

  @override
  String get screenOneRequest => 'Merge frames';

  @override
  String get screenOneRequestHelp =>
      'Several frames drawn at once (or a set) go in one request: fewer requests, and the translator sees all the text together. Off: each frame in a request of its own. “Frame as one text” sets how much of each frame is read.';

  @override
  String get screenDisplayOver => 'Over the text';

  @override
  String get screenDisplayWindow => 'In a window';

  @override
  String get screenDisplayHelp =>
      'Over the text: the translation covers the original. In a window: the text is read in its frame and the translation is shown in a window of its own; drag the window anywhere, stretch it by its corner, the wheel changes the text size. The frame itself moves with ✥ on its buttons.';

  @override
  String screenEmptyFrame(int n, String reason) {
    return 'frame $n: $reason';
  }

  @override
  String get screenEmptyBlank =>
      'The picture of the frame is all one colour. If there is text in it, the program does not let its window be pictured (protected video, a game in exclusive full screen): try windowed or borderless mode.';

  @override
  String get screenEmptyNoText =>
      'The detector found no text in the frame. Comics or manga: choose “Comics and manga” in Screen → Main, or translate “From picture” with “Frame as one text”.';

  @override
  String get screenEmptyUnreadable =>
      'Text was found but not read. Try a larger frame or another recognition level.';

  @override
  String get screenEmptyUntranslated =>
      'The text was read but there is no translation: the translator (or the model) returned nothing. What was sent and what the server answered: the request history.';

  @override
  String get screenEmptySameText =>
      'The translation came back the same as the text: a name, a number, or the language of the text is set wrong (Settings → Screen → Language of the text).';

  @override
  String get screenViewSimple => 'Simple';

  @override
  String get screenViewFull => 'Advanced';

  @override
  String get screenGroupTranslation => 'Translation';

  @override
  String get screenSourceLabel => 'Language of the text on the screen';

  @override
  String screenSourceSame(String name) {
    return 'As in the program ($name)';
  }

  @override
  String get screenContentLabel => 'What is on the screen';

  @override
  String get screenContentScreens => 'Sites, games, programs (lines of text)';

  @override
  String get screenContentComics =>
      'Comics and manga (speech bubbles, vertical text)';

  @override
  String get screenContentHelp =>
      'How text is found in a frame. Lines suit sites and games; for comics and manga the bubble finder of the editor works better (vertical Japanese text is not cut across). A model by key with \"Frame as one text\" reads the frame itself, without finding text.';

  @override
  String get screenPreviewOriginal =>
      'Wo hast du den Schlüssel versteckt? Ich warte am Tor.';

  @override
  String get screenPreviewTranslation =>
      'WHERE DID YOU HIDE THE KEY? I\'LL WAIT AT THE GATE.';

  @override
  String get screenPlateColour => 'Plate colour';

  @override
  String get screenTextColour => 'Text colour';

  @override
  String screenOpacity(String percent) {
    return 'Plate opacity: $percent %';
  }

  @override
  String get screenTextCase => 'Letter case';

  @override
  String get screenTextSize => 'Text size';

  @override
  String get screenSizeAuto => 'By itself';

  @override
  String get screenSizeOwn => 'My own';

  @override
  String screenSizeOwnValue(int n) {
    return 'Size: $n';
  }

  @override
  String screenSizeScale(String percent) {
    return 'About the original\'s size × $percent %';
  }

  @override
  String get screenSizeHelp =>
      'Auto chooses a size based on the original. Custom sets a preferred size. In both modes the text wraps and shrinks to fit. You can also use A− and A+ in the ball menu.';

  @override
  String screenMinFont(int n) {
    return 'Preferred minimum: $n';
  }

  @override
  String get screenAlignLeft => 'Lines from the left (off: centred)';

  @override
  String get screenDisplay => 'Where translations appear';

  @override
  String get screenWindowOriginal => 'The window shows the text read too';

  @override
  String get screenTapToClose => 'A click on a translation takes it away';

  @override
  String get screenTapToCloseHelp =>
      'A one-time translation goes; a watched one hides until its text changes. Off: clicks go through the translations to the program under them.';

  @override
  String get screenEscToClose => 'Esc takes the one-time translations away';

  @override
  String get screenEscToCloseHelp =>
      'Only while there are some on the screen; watched frames stay, and the rest of the time Esc belongs to the game.';

  @override
  String get screenHighlight => 'Outline the frame being read';

  @override
  String get screenHighlightHelp =>
      'A yellow frame shows what goes to reading — and, with a translator or a model over the network, what is sent (the whole screen too).';

  @override
  String get screenFrameButtons =>
      'Buttons over each frame (✥ / ⤢ / eye / ⟳ / ×)';

  @override
  String get screenFrameButtonsHelp =>
      'A bar over the frame: ✥ moves the frame, ⤢ changes it (moved, stretched by a corner, then read again), the eye hides or shows its translation (hold: the original), ⟳ reads it again, × removes it. Off: no bar, only the plate of the translation stays. The outline of the frame being read is a switch of its own below.';

  @override
  String get screenGroupFrames => 'Frames and watching';

  @override
  String get screenWatchMode => 'Watched frames are read again';

  @override
  String get screenWatchAuto => 'by themselves';

  @override
  String get screenWatchManual => 'on request';

  @override
  String get screenWatchHow =>
      'By themselves: a watched frame looks at the screen every so often and compares the picture with the one it read last; when it has changed and is still on the next look (text being typed), it is read and translated again. A reading that differs by a letter keeps the translation. On request: only \"Again\" in the ball\'s menu, its key or ⟳ on the frame reads it — for slow or paid translators.';

  @override
  String get screenWatchSeconds => 'Look at the screen every (seconds, 0.2–60)';

  @override
  String get screenBallEmpty =>
      'orange — nothing to show over a frame (why: on the frame and in the menu)';

  @override
  String get screenKeyRefused => 'Taken by another program: choose another key';

  @override
  String get screenKeyCaptureBody =>
      'Press the keys. They work in every program while the Screen Translator is on, so use Ctrl or Alt with a letter, or F1–F24.';

  @override
  String get screenKeyNeedsModifier =>
      'Add Ctrl or Alt (or choose F1–F24, Pause, Scroll Lock, Insert): a key alone would be taken from every program.';

  @override
  String get screenKeyReserved =>
      'Esc takes the translations away; choose another key.';

  @override
  String get screenKeyUnknown => 'This key cannot be a global key.';

  @override
  String get screenLastEmpty => 'The last frame that showed nothing';

  @override
  String get screenLastEmptyHelp =>
      'What the Screen Translator saw when nothing could be shown (logs/screen_last_empty.png): open it in the editor to see what is found and read there.';

  @override
  String get screenViewHelp =>
      'Simple hides the frame buttons and highlighting. Advanced shows both.';

  @override
  String get screenViewSimpleTip => 'Hide the frame buttons and highlighting';

  @override
  String get screenViewFullTip => 'Show the frame buttons and highlighting';

  @override
  String get screenViewCustom =>
      'The frame buttons and highlighting are set separately.';

  @override
  String get screenChooseColour => 'Palette';

  @override
  String get screenColourHue => 'Hue';

  @override
  String get screenColourInvalid =>
      'Enter a six-digit HEX colour, such as #202020.';

  @override
  String get screenWindowOriginalHelp =>
      'For “In a window”: the text read shows under the translation.';

  @override
  String get screenDisplayOverHelp =>
      'The translation covers the original in place.';

  @override
  String get screenDisplayWindowHelp =>
      'Draw a frame in one place — the translation shows in a window elsewhere. The window moves, stretches and remembers its place; ✥ moves the source frame.';

  @override
  String get screenDisplayOverSteps =>
      'Over the text: the plate of the translation covers the original. For the plate alone, switch off “Buttons over each frame” and “Outline the frame being read”.';

  @override
  String get screenDisplayWindowSteps =>
      'In a window: 1) draw a frame (Once or Watch) — its text is read where it is; 2) the translation shows in a window of its own — drag it by its top bar and stretch it by its corner, the place is remembered for the next windows; 3) ✥ on the frame’s buttons moves the source frame, and Watch reads that one; the wheel over the window changes the text size.';

  @override
  String get screenFrameButtonsWindowHint =>
      'In a window, ✥ moves the source frame: without the buttons it can only be drawn again.';

  @override
  String get screenDetails => 'Details';

  @override
  String get screenDetailsHelp =>
      'Open Screen → History: the last frame that showed nothing. What was sent and what the server answered: the request history in Screen → Recognition.';

  @override
  String get screenSettingsNew =>
      'new settings from the next reading (Again: now)';

  @override
  String get screenDiagnostics => 'When nothing is shown';

  @override
  String get screenDiagnosticsHelp =>
      'The short reason shows in the ball’s menu and over the frame. For details: the request history (what went to the model or the translator and what came back) and the last frame that showed nothing (Screen → History).';

  @override
  String get screenEmptyModelNoText =>
      'The model got the whole frame but found no text in it (an empty answer). Check there is text in the frame and that the chosen model sees pictures (Screen → Recognition).';

  @override
  String get screenEmptyModelNoTranslation =>
      'The model returned no translation. With “Translation only, no original” the text it read was not asked for, so there is no telling whether it read anything: switch that off in Screen → Recognition to see the original too.';

  @override
  String get screenEmptyShortBlank => 'the picture is all one colour';

  @override
  String get screenEmptyShortNoText => 'the detector found no text';

  @override
  String get screenEmptyShortUnreadable => 'text found but not read';

  @override
  String get screenEmptyShortModelNoText =>
      'the model found no text in the frame';

  @override
  String get screenEmptyShortModelNoTranslation =>
      'the model returned no translation (no original was asked for)';

  @override
  String get screenEmptyShortUntranslated => 'text read, no translation';

  @override
  String get screenEmptyShortSameText =>
      'the translation is the same as the text';

  @override
  String get screenModeImage => 'From picture · 1 request';

  @override
  String get screenModeOcr => 'OCR + translation';

  @override
  String get screenModeLabel => 'How it translates';

  @override
  String get screenModeImageHelp =>
      'The picture of the frame goes to the model that sees pictures, asked to translate at once: it reads and translates in one request over the network. No separate OCR or translator. “Frame as one text” sets how much of the frame goes.';

  @override
  String get screenModeOcrHelp =>
      'First the OCR reads the text in the frame, then the screen’s translator translates what was read — two steps.';

  @override
  String get screenModeNeedsModel =>
      '“From picture” needs a model that sees pictures: in Screen → Recognition choose the engine “Model by key: OpenRouter” or “Model by key: own server” and a model. Click to open.';

  @override
  String screenModeLocalHint(String name) {
    return 'Now $name reads the text on this computer, so it is “OCR + translation”. To translate from the picture in one request, choose “Model by key: OpenRouter” or “Model by key: own server” in “Recognition engine of the screen” above, and a model that sees pictures.';
  }

  @override
  String screenMergeLimit(int n) {
    return 'The model takes up to $n pictures in one request (“Pictures in one request”); more go in the next one.';
  }

  @override
  String get screenOnlyTranslation => 'Translation only, no original';

  @override
  String get screenOnlyTranslationHelp =>
      'The model writes only the translation — a shorter, cheaper answer. The text read does not come: the window shows no original, the history has none, and an empty answer does not tell whether it read anything.';

  @override
  String get screenOnlyTranslationOff => 'Works with “From picture”.';

  @override
  String get screenTranslatorByModel =>
      'Now “From picture”: the reading model translates (Screen → Recognition) and this translator is not called. It works with “OCR + translation”.';

  @override
  String screenOcrLine(String name) {
    return 'OCR: $name';
  }

  @override
  String screenOcrLineImage(String name) {
    return 'From picture: $name';
  }

  @override
  String screenOcrHelp(String what) {
    return 'Reads: $what. Then the screen’s translator translates.';
  }

  @override
  String screenOcrHelpImage(String what) {
    return '$what: reads the picture of the frame and translates it at once — one request, no separate OCR or translator.';
  }

  @override
  String screenOcrConnection(String name) {
    return 'connection “$name”';
  }

  @override
  String screenOcrModel(String name) {
    return 'model $name';
  }

  @override
  String get screenOcrOpen => 'Click to open Screen → Recognition.';

  @override
  String get screenOcrOwnServer => 'Own server';

  @override
  String get screenOcrConnectionMissing => 'connection deleted';

  @override
  String get screenOcrNoModel => 'no model chosen';

  @override
  String get screenOcrUnknown => 'engine not available';

  @override
  String screenOcrProblem(String problem) {
    return 'Recognition: $problem — click the OCR line.';
  }

  @override
  String get screenOcrGroup => 'Recognition and how it translates';

  @override
  String get screenOcrEngine => 'Recognition engine of the screen';

  @override
  String get screenOcrConnectionLabel => 'Connection of “Own server”';

  @override
  String get screenOcrConnectionHelp =>
      'The address, key and request template are shared with this connection of “Own server”; the screen’s model is its own, below.';

  @override
  String get screenOcrConnectionGone => 'A deleted connection';

  @override
  String get screenOcrOwnAddress => 'An address of its own (older settings)';

  @override
  String get screenOcrMissingTitle =>
      'The connection the screen read through was deleted';

  @override
  String get screenOcrMissingHelp =>
      'Until another is chosen, no pictures of the screen are sent anywhere. Choose a connection below, take the first one, or read on this computer.';

  @override
  String screenOcrUseFirst(String name) {
    return 'Use “$name”';
  }

  @override
  String get screenOcrUseLocal => 'Read on this computer';

  @override
  String screenSourceLink(String name) {
    return 'Language of the text: $name';
  }

  @override
  String get screenSourceLinkHelp =>
      'One setting of the screen for reading and translating; changed in Screen → Main.';

  @override
  String get screenSourceChange => 'Change';

  @override
  String get screenFindGroup => 'Finding text on the screen';

  @override
  String get screenFindNotUsed =>
      'Now “From picture” with “Frame as one text”: the frame goes whole to the model and no text is looked for (these settings are for “OCR + translation” and frames not taken whole).';

  @override
  String get screenProfileEditor => 'As in the editor';

  @override
  String get screenProfileOwn => 'Own settings for the screen';

  @override
  String get screenProfileEditorHelp =>
      'The screen reads and translates with the editor\'s settings as they are now: what finds the text, the OCR and its model, the level, the preparation of small text, the check of lines, the order, the language and the translator with its level. A change in the editor applies from the next reading.';

  @override
  String get screenProfileOwnHelp =>
      'The screen has its own detector, OCR and model, level, preparation, language and translator with its level; the editor\'s settings do not change them, and changing them here does not change the editor.';

  @override
  String get screenProfileEditorDiffs =>
      'Unlike the editor: the frame is a picture of its own (a crop, no project, glossary or earlier pages of the chapter), the picture never goes to a text translator, a model reading the frame gets the frame alone, and the editor\'s mask, cleaning and lettering are not run — the translation is drawn over the screen.';

  @override
  String get screenProfileCopyToOwn => 'Copy to own settings';

  @override
  String get screenProfileCopyEditor => 'Copy the editor\'s settings';

  @override
  String get screenProfileBack => 'Back to “As in the editor”';

  @override
  String get screenProfileOpenEditor => 'Editor settings';

  @override
  String get screenSummaryTitle => 'The screen works with';

  @override
  String get screenSummaryFind => 'Finding text';

  @override
  String get screenSummaryOcr => 'OCR';

  @override
  String get screenSummaryLevel => 'Recognition level';

  @override
  String get screenSummaryPrep => 'Small text preparation';

  @override
  String get screenSummaryCheckLines => 'Check of lines';

  @override
  String get screenSummaryByModel =>
      'the reading model translates (From picture)';

  @override
  String get screenOn => 'on';

  @override
  String get screenOff => 'off';

  @override
  String get screenOwnFindHelp =>
      'For the screen only: the editor\'s settings stay as they are.';

  @override
  String get screenOwnDetector => 'Finding text (screen)';

  @override
  String get screenOwnLevel => 'Recognition level (screen)';

  @override
  String get screenOwnTextPrep => 'Small text preparation (screen)';

  @override
  String get screenOwnCheckLines => 'Check the lines of comic blocks';

  @override
  String get screenOwnCheckLinesHelp =>
      'Before reading, the PP-OCR line detector redoes lines split wrongly (as in the editor for comics).';

  @override
  String screenLevelUnavailable(String level) {
    return '“$level” (unavailable for this language)';
  }

  @override
  String screenOcrLevel(String level) {
    return 'level $level';
  }

  @override
  String get screenOcrDefaultJapanese => 'manga-ocr, large text PP-OCR';

  @override
  String get screenOcrDefaultAuto => 'by script: PP-OCR / manga-ocr';

  @override
  String screenOfflineAuto(String level) {
    return 'auto: $level';
  }

  @override
  String get screenOfflineQuick => 'quicker';

  @override
  String screenOfflinePairProblem(String source, String target) {
    return 'The offline translator at “Low” (OPUS-MT) translates only English ↔ Russian, not $source → $target. Choose the level “Medium” or higher (Index-Translate) in Screen → Main, or another translator.';
  }

  @override
  String screenNotApprovedImages(String host) {
    return 'Sending pictures of the screen to $host is not allowed: nothing was sent. Turn the Screen Translator off and on to be asked.';
  }

  @override
  String screenNotApprovedText(String host) {
    return 'Sending the text of the screen to $host is not allowed: nothing was sent. Turn the Screen Translator off and on to be asked.';
  }

  @override
  String screenErrorRead(String error) {
    return 'reading failed: $error';
  }

  @override
  String screenErrorTranslate(String error) {
    return 'translation failed: $error';
  }

  @override
  String screenPartial(int n, int missing) {
    return 'frame $n: $missing blocks without a translation (the answer was not whole)';
  }

  @override
  String get screenModeByEditor =>
      'As in the editor: the way of reading is the editor\'s (its OCR settings). For a way of the screen\'s own, choose “Own settings for the screen”.';

  @override
  String screenTranslatorEditor(String name) {
    return 'as in the editor ($name)';
  }

  @override
  String get screenTranslatorByEditor =>
      'As in the editor: the editor\'s translator with its level. Opens the settings, where “Own settings for the screen” can have another.';

  @override
  String get screenLastReading => 'The last reading';

  @override
  String screenDetailsFind(String detector, String prep) {
    return 'Finding text: $detector; preparation: $prep';
  }

  @override
  String screenDetailsOcr(String engines, String level) {
    return 'OCR: $engines; level: $level';
  }

  @override
  String get screenDetailsCheckLines =>
      'The lines were checked (PP-OCR line detector).';

  @override
  String screenDetailsLanguages(String set, String told) {
    return 'Language of the text: $set; told to the translator: $told';
  }

  @override
  String screenDetailsTranslator(String name) {
    return 'Translates: $name.';
  }

  @override
  String screenDetailsCounts(
    int found,
    int read,
    int translated,
    int remembered,
    int ms,
  ) {
    return 'Blocks found $found, read $read, translated $translated (from memory $remembered); $ms ms';
  }

  @override
  String get screenProfileOwnShort => 'Own';

  @override
  String screenPackFailed(int frames, String error) {
    return 'the request for $frames frames together failed: $error. ⟳ on a frame or “Read apart” in the menu reads them one by one.';
  }

  @override
  String get screenReadApart => 'Read apart';

  @override
  String get screenReadApartHelp =>
      'The frames whose request together failed are read one by one (a request each).';

  @override
  String get screenWaitingWorker => 'Waiting for the worker to be free';

  @override
  String get screenWaitingEditor =>
      'Waiting for the translation in the editor to finish';

  @override
  String get phonePage => 'Page';

  @override
  String get phoneMore => 'More';

  @override
  String get phoneUi => 'Interface on a phone held upright';

  @override
  String get phoneUiPhone => 'For a phone';

  @override
  String get phoneUiDesktop => 'As on the computer (smaller)';

  @override
  String get phoneUiHelp =>
      '\"For a phone\": one panel at a time (pages, the page, the text), switched at the bottom. \"As on the computer\": the same window as on a computer, made smaller to fit the width of the screen. On its side the phone shows the computer\'s layout anyway.';

  @override
  String get uiScale => 'Interface size';

  @override
  String get uiScaleHelp =>
      'The whole interface smaller or larger: buttons, panels, menus and dialogs, in every layout and position. The page in the viewer keeps its own zoom. 100 % is the usual size.';

  @override
  String get immersive => 'Full screen (hide the status bar)';

  @override
  String get immersiveHelp =>
      'The status bar and the navigation buttons are hidden. Swipe from the edge of the screen to show them for a moment; the program\'s buttons move out from under them.';

  @override
  String get screenOverlayNeeded =>
      'The Screen Translator shows its ball and the translations over other apps. Android asks you to allow that once: in the settings that open, turn on \"Display over other apps\" for Comic Translate Screen, come back and turn the Screen Translator on again.';

  @override
  String get screenOverlayOpen => 'Open the settings';

  @override
  String get screenCaptureDenied =>
      'Capturing the screen was not allowed: without it the Screen Translator cannot see what to translate. Android asks each time it is turned on.';

  @override
  String get screenChooseHintTouch =>
      'Draw a frame around the text with your finger. A tap without drawing, Back or \"Cancel\" goes back.';

  @override
  String get screenMultiHintTouch =>
      'Draw frames around all the places with your finger, then \"Translate\". \"Cancel\" or Back goes back.';

  @override
  String get screenPlateTouch => 'A touch on a translation';

  @override
  String get screenPlateTap => 'A tap takes it away';

  @override
  String get screenPlateSwipe =>
      'A swipe up takes it away, a press held shows the original';

  @override
  String get screenPlateThrough => 'Goes through to the app below';

  @override
  String get screenNotificationText =>
      'The Screen Translator is on. \"Stop\" turns it off.';

  @override
  String get screenNotificationStop => 'Stop';

  @override
  String get backupPassword => 'The file\'s password';

  @override
  String get backupPasswordAgain => 'The password again';

  @override
  String get backupPasswordHelp =>
      'At least 6 characters. Without it the file cannot be opened: remember it.';

  @override
  String get backupPasswordShort => 'At least 6 characters.';

  @override
  String get backupPasswordMismatch => 'The passwords differ.';

  @override
  String backupSaved(String where) {
    return 'Saved: $where';
  }

  @override
  String get backupWrongPassword => 'The password does not open this file.';

  @override
  String get backupBadFile =>
      'This is not a file of everything of Comic Translate Screen (or it is damaged).';

  @override
  String backupFailed(String error) {
    return 'It did not work: $error';
  }

  @override
  String get settingsTransfer => 'Export and import';

  @override
  String get transferHint =>
      'To move the settings together with keys and own servers, or to share them: the \"Export and import\" section.';

  @override
  String get transferExportTitle => 'Export';

  @override
  String get transferExportHelp =>
      'Choose what goes into the file. Without the keys the file can be shared: it holds nothing secret (only the addresses of own servers, if you choose them).';

  @override
  String get transferAll => 'All / none';

  @override
  String get transferPartComic => 'Comic translator';

  @override
  String get transferPartComicHelp =>
      'Reading, translating, cleaning, text, enlarging, export, the exchange with a chat, the languages and the chosen models (the model files themselves are not carried).';

  @override
  String get transferPartScreen => 'Screen Translator';

  @override
  String get transferPartScreenHelp =>
      'Its look, menu, reading and translating.';

  @override
  String get transferPartServers => 'Own servers and templates';

  @override
  String get transferPartServersHelp =>
      '\"Own server\" connections, request templates and prompts (without keys).';

  @override
  String get transferPartKeys => 'API keys';

  @override
  String get transferPartKeysHelp =>
      'Only under a password: without it nobody opens them.';

  @override
  String get transferPartInterface => 'Interface and keys';

  @override
  String get transferPartInterfaceHelp =>
      'Language, theme, panels, keyboard shortcuts.';

  @override
  String get transferExport => 'Save to a file…';

  @override
  String get transferNothing => 'Choose at least one thing.';

  @override
  String get transferImportTitle => 'Import';

  @override
  String get transferImportHelp =>
      'Open a file: the program shows what is in it and applies only what is ticked, all of it or nothing. The models folder, the graphics card, recent projects and the phone\'s layout stay as they are here.';

  @override
  String get transferOpen => 'Open a file…';

  @override
  String transferFrom(String program) {
    return 'Made by: $program';
  }

  @override
  String get transferApply => 'Apply what is ticked';

  @override
  String transferApplied(String parts) {
    return 'Applied: $parts';
  }

  @override
  String get saveCopy => 'Save a copy…';

  @override
  String get saveLogs => 'Save logs…';

  @override
  String get screenNotificationBall => 'Ball back';

  @override
  String get passwordShow => 'Show the password';

  @override
  String get passwordHide => 'Hide the password';

  @override
  String get transferShare => 'To give to someone else';

  @override
  String get transferLegacy =>
      'A backup of an earlier build: everything in it is under its password.';

  @override
  String transferRollbackFailed(String cause, String left) {
    return 'The import stopped ($cause), and these could not be put back as they were: $left. Check them (the keys in the server settings), or import the file again.';
  }

  @override
  String get screenMenuFit => 'The ball\'s menu size';

  @override
  String get screenMenuScroll =>
      'As large as ever (scrolled where it does not fit)';

  @override
  String get screenMenuShrink =>
      'Smaller: whole on the short side, upright and on its side alike';

  @override
  String get screenMenuFitHelp =>
      'As large as ever: on a phone on its side the menu is scrolled with a finger (or the mouse wheel). Smaller: drawn so that all of it fits the screen\'s short side, the same size upright and on its side.';

  @override
  String get screenSourceAuto => 'Auto (by the letters)';

  @override
  String get screenSourceHelp =>
      'The screen often shows another language than the comics: a Japanese manga while the program is set to English. \"Auto (by the letters)\" tells the language by its letters: Japanese, Chinese, Korean, Cyrillic, Latin. Languages of one alphabet (English, French, Spanish…) are not told apart: choose the language itself for them.';

  @override
  String get transferShareHelp =>
      'No keys. In every address of the settings the login, the \"#…\" and the query after \"?\" go. Still in the file: server addresses, prompts and your own instructions, the chosen models and languages. Look at the file before you give it.';

  @override
  String get modelsInstalledOnly => 'Downloaded only';

  @override
  String get modelsNothingFound => 'No model fits the search.';

  @override
  String get modelsSearchClear => 'Clear the search';

  @override
  String get modelsSearchLocal =>
      'Search: name, language, purpose, file, site or licence';

  @override
  String get cleanupChats => 'Chats (the chat library)';

  @override
  String get cleanupExchange => 'Folders of the manual exchange with a chat';

  @override
  String get cleanupAutosave => 'The project\'s autosave';

  @override
  String get cleanupKeysHelpAndroid =>
      'From the phone\'s secure storage: you will have to enter them again.';

  @override
  String get cleanupHelp2 =>
      'Delete what the program keeps here, by choice: keys, history, logs, cache… The models have a button of their own. \"Delete the program…\" removes the program itself, with its models or keeping them.';

  @override
  String get modelsCleanupOpen => 'Clear the models…';

  @override
  String get modelsCleanupTitle => 'Delete the downloaded models?';

  @override
  String modelsCleanupBody(String n, String size) {
    return 'Models: $n, $size in all. They can be downloaded again in Settings → Models.';
  }

  @override
  String get modelsCleanupNone => 'No models are downloaded.';

  @override
  String modelsCleanupDone(String size) {
    return 'The models were deleted: $size.';
  }

  @override
  String get uninstallOpen => 'Delete the program…';

  @override
  String get uninstallTitle => 'Delete the program';

  @override
  String get uninstallWithModels => 'With the models';

  @override
  String get uninstallWithModelsHelp =>
      'Everything goes: the program, settings, keys, history and the downloaded models.';

  @override
  String get uninstallKeepModels => 'Keep the models';

  @override
  String get uninstallKeepModelsHelp =>
      'Everything but the downloaded models goes: installed again, the program finds them and downloads nothing.';

  @override
  String get uninstallAndroidKeep =>
      'In the system\'s dialog tick \"Keep app data\" when it offers it: only the models are left in it.';

  @override
  String get uninstallConfirm => 'Delete';

  @override
  String get uninstallWindowsSteps =>
      'The program closes; a few seconds later its files and data are deleted. The data folder goes whole only when it is the program\'s default one; from a data folder of your own (CTS_DATA_DIR) only the program\'s files go. Only the keys of this data folder are deleted: a copy of the program with another data folder keeps its own.';

  @override
  String get uninstallWindowsByHand =>
      'The program\'s folder has no list of its files (cts-files.txt, in the archive since this version): it opens in Explorer, delete it yourself.';

  @override
  String get uninstallAndroidPlain =>
      'The system\'s uninstall dialog opens; until you confirm there, nothing is deleted.';

  @override
  String get uninstallAndroidClearFirst =>
      'First delete everything but the models (keys, settings, history). This cannot be undone, even if you cancel in the system\'s dialog.';

  @override
  String get uninstallClearAndDelete => 'Clear and delete';

  @override
  String get screenOpenRecognition => 'Recognition settings';

  @override
  String get screenPlateWholeScreen =>
      'Anywhere on the screen: held — the original of all, swipe up — all away';

  @override
  String get screenPlateTouchHelp2 =>
      'A one-time translation goes, a watched one hides until its text changes. \"Swipe up\": while a finger (or the mouse button) holds a translation, its original shows; let go, the translation is back. \"Anywhere on the screen\": the same for every translation at once, by a press or a swipe anywhere, over the game too (handy with a phone in one hand); while a translation is shown, the app under it gets no touches, the ball and its menu work as always. \"Passes through\": touches and clicks go to the app under the translation (on Android the translations are a little see-through then).';

  @override
  String get screenPartPlate => 'Plate';

  @override
  String get screenPartDisplay => 'Display and touches';

  @override
  String get screenPartFrames => 'Frames';

  @override
  String get screenWholeAreaHint =>
      'Draw what \"Translate the whole screen\" takes instead of the whole screen (a game\'s window without the browser\'s bar, say); on a phone, for the way it is held now. \"Cancel\" keeps it as it was.';

  @override
  String get screenWholeAreaSet =>
      'Set the area \"the whole screen\" stands for: draw what to take instead';

  @override
  String get screenWholeAreaReset => 'Reset: the whole screen again';

  @override
  String get screenWholeAreaTitle => 'The area of \"the whole screen\"';

  @override
  String get screenWholeAreaHelp =>
      '\"Translate the whole screen\" can take an area of yours instead: a game\'s window without the browser\'s bar, or without the phone\'s icons. It is drawn with ✎ beside it in the ball\'s menu; on a phone, apart for upright and on its side.';

  @override
  String get screenWholeAreaNone => 'Not set: the whole screen is taken.';

  @override
  String get screenWholeAreaKept => 'An area is set';

  @override
  String get screenWholeAreaPortrait => 'Upright: an area is set';

  @override
  String get screenWholeAreaLandscape => 'On its side: an area is set';

  @override
  String get screenWholeAreaResetShort => 'Reset';

  @override
  String get screenWholeNoBars => 'Without the status bar and the bottom bar';

  @override
  String get screenWholeNoBarsHelp =>
      'With no area of yours, \"the whole screen\" on a phone leaves out the status bar (clock, battery, icons), the bottom bar and the cutout. Some phones tell their size inexactly: then turn it off.';

  @override
  String get screenEditHint =>
      'A frame drawn: drag inside to move it, a corner to stretch it, × to take it away.';

  @override
  String get screenEditHintTouch =>
      'A frame drawn: drag inside to move it, a corner to stretch it, × to take it away.';

  @override
  String get screenEditBack => 'A step back';

  @override
  String get screenEditForth => 'A step forward again';

  @override
  String get settingsProfiles => 'Profiles and templates';

  @override
  String get profilesTitle => 'Translation profiles';

  @override
  String get profilesHelp =>
      'A translator and a reader saved under a name and switched in one go: say \"My key\" and \"DeepSeek\" for when the key stops working. Switched here, beside the translator in the editor and in the ball\'s menu. The keys stay where they are: a profile names the translator and the connection, never a key.';

  @override
  String get profilesForScreenOwn =>
      'The screen has settings of its own: a profile is taken from and put in place for the screen here.';

  @override
  String get profilesForScreenEditor =>
      'The screen works as in the editor: a profile here changes the editor\'s settings, and the screen follows.';

  @override
  String get profilesNone =>
      'No profiles yet. Set the translator and the reader as you want them and save them as a profile.';

  @override
  String get profilesApply => 'Apply';

  @override
  String get profilesUpdate => 'Save the current ones into it';

  @override
  String get profilesRename => 'Rename';

  @override
  String get profilesDelete => 'Delete';

  @override
  String get profilesUndo => 'Undo';

  @override
  String get profilesSave => 'Save the current ones as a profile…';

  @override
  String get profilesName => 'Profile name';

  @override
  String get profilesSaveFromEditor =>
      'The editor\'s translator and reader as they are now.';

  @override
  String get profilesSaveFromScreen =>
      'The screen\'s translator and reader as it works now.';

  @override
  String get profilesNameTaken => 'There is a profile of that name';

  @override
  String profilesSaved(String name) {
    return 'Profile \"$name\" saved';
  }

  @override
  String profilesApplied(String name) {
    return 'Profile \"$name\" applied';
  }

  @override
  String profilesDeleted(String name) {
    return 'Profile \"$name\" deleted';
  }

  @override
  String profilesSummary(String translator, String reader) {
    return 'Translator: $translator · Reading: $reader';
  }

  @override
  String profilesSummaryImage(String reader) {
    return 'From the picture: $reader';
  }

  @override
  String get profilesManage => 'Profiles…';

  @override
  String get profilesSwitch =>
      'Translation profiles: switch the translator and the reader';

  @override
  String profilesSwitchNow(String name) {
    return 'Translation profile: $name';
  }

  @override
  String get screenProfileUse =>
      'A translation profile: the translator and the reader in one go (for the screen\'s own settings, or the editor\'s it follows)';

  @override
  String get guideTitle => 'Mini guide';

  @override
  String get guideSkip => 'Skip';

  @override
  String get guideNever => 'Don\'t show again';

  @override
  String get guideBack => 'Back';

  @override
  String get guideNext => 'Next';

  @override
  String get guideDone => 'Done';

  @override
  String get guideShow => 'Show the mini guide';

  @override
  String get guideWelcomeTitle => 'Welcome!';

  @override
  String get guideWelcomeText =>
      'Comic Translate Screen translates comics and manga a chapter at a time, and its Screen Translator translates games, sites and videos right over the screen. A few steps, and you know where things are.';

  @override
  String get guideOpenTitle => 'Open the pages';

  @override
  String get guideOpenText =>
      'The folder button at the top left: files, a folder or a saved project. The pages come into the list.';

  @override
  String get guideTranslatorTitle => 'Languages and translator';

  @override
  String get guideTranslatorText =>
      'Choose the languages of the original and of the translation at the top. Beside them, what translates: your key, your own server or the offline translator; press it to set it up. The bookmarks icon switches your saved profiles.';

  @override
  String get guideTranslateTitle => 'Translate';

  @override
  String get guideTranslateText =>
      '\"Translate\": the whole chapter or the pages chosen. Correct the text in the text panel, and save the pages done with \"Export\".';

  @override
  String get guideScreenTitle => 'Screen Translator';

  @override
  String get guideScreenText =>
      'The 文A button turns on translating over other programs and games. A ball appears: a tap opens its menu, a double tap translates the whole screen, a press held shows the original. Draw an area, or \"Watch\" it to translate it again when it changes.';

  @override
  String get guideSettingsTitle => 'Settings and help';

  @override
  String get guideSettingsText =>
      'The gear opens every setting, with a search. There are \"Profiles and templates\", \"Export and import\" to carry everything to another device, and the help. This guide is shown again from Settings → General.';

  @override
  String get backupOfferTitle => 'Save a copy first?';

  @override
  String get backupOfferUninstall =>
      'The program deletes its settings, keys and history. This action cannot be undone.';

  @override
  String get backupOfferClear =>
      'The data chosen is deleted and does not come back. The settings and profiles can be saved to a file first and brought back with \"Import\".';

  @override
  String get backupOfferWhat =>
      'The copy contains comic and screen settings, custom servers, interface settings and translation profiles. It excludes history and saved settings templates.';

  @override
  String get backupOfferPassword =>
      'Password for the keys (if you want them in the copy)';

  @override
  String get backupOfferPasswordHelp =>
      'Without a password the API keys are not in the copy. With one (6 characters or more) they go locked by it.';

  @override
  String get backupOfferWithout => 'Without a copy';

  @override
  String get backupOfferSave => 'Save a copy…';

  @override
  String get fontSampleDefault => 'Hey! Did you see that?!';

  @override
  String get fontSampleLabel => 'Sample text';

  @override
  String get fontAll => 'All fonts…';

  @override
  String get fontGalleryTitle => 'Fonts';

  @override
  String get fontPlaceAll => 'All';

  @override
  String get fontPlaceHere => 'In the program';

  @override
  String get fontPlaceCatalog => 'To download';

  @override
  String get fontKindSpeech => 'Speech';

  @override
  String get fontKindCaptions => 'Captions';

  @override
  String get fontKindHandwriting => 'Handwriting';

  @override
  String get fontKindShouts => 'Shouts and SFX';

  @override
  String get fontKindTech => 'Tech';

  @override
  String get fontKindOwn => 'Added';

  @override
  String fontDownload(String size) {
    return 'Download ($size MB)';
  }

  @override
  String fontDownloadAll(String size) {
    return 'Download all ($size MB)';
  }

  @override
  String fontDownloadFailed(String font, String error) {
    return '$font was not downloaded: $error';
  }

  @override
  String get fontCatalogNote =>
      'Fonts to download are free (SIL Open Font License), from the Google Fonts collection on GitHub; each goes into the program\'s fonts folder.';

  @override
  String get fontNoneHere => 'No fonts here';

  @override
  String get workTitle => 'Progress';

  @override
  String get workEmpty =>
      'Nothing has run yet: what Translate or a step does shows here, step by step.';

  @override
  String workRunStart(String pages) {
    return 'Start: pages to do — $pages';
  }

  @override
  String workStepStart(String step, String pages) {
    return '$step: pages — $pages';
  }

  @override
  String workPage(String n, String of, String name) {
    return 'Page $n of $of: $name';
  }

  @override
  String workRunEnd(String done, String skipped, String time) {
    return 'Done: pages — $done, skipped — $skipped, in $time';
  }

  @override
  String workRunStopped(String time) {
    return 'Stopped after $time';
  }

  @override
  String get workStepEnd => 'The step is finished';

  @override
  String get workStepFailed =>
      'The step stopped (an error, or stopped by hand)';

  @override
  String workDownload(String model, String size) {
    return 'Downloading the model $model ($size MB)';
  }

  @override
  String workDownloaded(String model) {
    return 'The model $model is downloaded';
  }

  @override
  String workSent(String host, String blocks) {
    return 'Sent to $host: bubbles — $blocks';
  }

  @override
  String workSentPictures(String host, String blocks, String pictures) {
    return 'Sent to $host: bubbles — $blocks, pictures — $pictures';
  }

  @override
  String workReadSent(String host, String blocks) {
    return 'Reading on $host: bubbles — $blocks';
  }

  @override
  String get ocrLanguagesAndModels => 'Languages and models';

  @override
  String get ocrLanguagesLevels =>
      'The list shows the base models. English, Japanese, Korean and Chinese also support Medium, High and Ultra. In Auto, the level is applied by language to eligible blocks.';

  @override
  String get ocrWindowsLanguages =>
      'Languages available with the OCR packs installed in Windows.';

  @override
  String get ocrNoWindowsLanguages =>
      'Windows reported no installed OCR languages.';

  @override
  String get ocrLanguagesDependOnModel =>
      'Supported languages depend on the selected model or chat.';

  @override
  String workReadSentModel(String host, String model, String blocks) {
    return 'Reading on $host with $model · blocks: $blocks';
  }

  @override
  String workOcrModel(String model, String blocks) {
    return 'OCR · $model · blocks: $blocks';
  }

  @override
  String workTranslationModel(String model, String blocks) {
    return 'Translation · $model · blocks: $blocks';
  }

  @override
  String workOcrLevel(String level, String blocks) {
    return 'Applied level · $level · blocks: $blocks';
  }

  @override
  String workOcrAlternatives(String blocks) {
    return 'OCR alternatives saved · blocks: $blocks';
  }

  @override
  String get workOcrHighPartial => 'High without the fast check';

  @override
  String get aboutLocalChanges => 'Local changes';

  @override
  String workAnswer(String time) {
    return 'The answer came in $time';
  }

  @override
  String workRetry(String attempt) {
    return 'It did not work, trying again (attempt $attempt)';
  }

  @override
  String get workResend => 'Asking again for the bubbles the answer left out';

  @override
  String workFailed(String page, String error) {
    return 'Page $page: $error';
  }

  @override
  String workScreenRead(String blocks, String time) {
    return 'Screen read: bubbles — $blocks, in $time';
  }

  @override
  String get workScreenEmpty => 'Nothing to translate was found on the screen';

  @override
  String get workScreenTitle => 'How the last reading went';

  @override
  String workSeconds(String s) {
    return '$s s';
  }

  @override
  String workScreenFailed(String error) {
    return 'The reading failed: $error';
  }

  @override
  String get fontPlaceFavorites => 'Favourites';

  @override
  String get fontStar => 'Add to favourites';

  @override
  String get fontUnstar => 'Remove from favourites';

  @override
  String get fontDelete => 'Delete the font';

  @override
  String fontDeleteAsk(String font) {
    return 'Delete the font $font? Its file goes from the program\'s fonts folder; pages already drawn with it stay as they are.';
  }

  @override
  String fontDeleteBusy(String font) {
    return 'The font $font was not deleted: its file is in use (being read or open in another program). Try again in a moment.';
  }

  @override
  String get projectNameTitle => 'Project name';

  @override
  String get projectNameHelp =>
      'The project is kept in the program\'s projects folder (or a folder of it) and shows on the Projects page. To put a copy elsewhere, use Export.';

  @override
  String get orientation => 'Screen turning';

  @override
  String get orientationAuto => 'With the phone';

  @override
  String get orientationPortrait => 'Always upright (the phone\'s layout)';

  @override
  String get orientationLandscape =>
      'Always on its side (the computer\'s layout)';

  @override
  String get orientationHelp =>
      'Locks the program\'s screen upright or on its side, whatever way the phone is turned. Upright the program shows the phone\'s layout, on its side the computer\'s.';

  @override
  String get pageTick => 'Tick for the steps';

  @override
  String get pageUntick => 'Untick';

  @override
  String get pageGridHintTouch =>
      'A tap ticks a page for the steps (Find text, Read, Translate…), a double tap opens it, a long press picks it up to move it; ⋮ is the page\'s menu (delete and more).';

  @override
  String get memoryButton => 'Memory (RAM)';

  @override
  String get memoryUnknown =>
      'This system does not tell how much memory is in use.';

  @override
  String memoryLineHelp(String minutes) {
    return 'The graph shows the last $minutes min; its top is all the memory of the device. The thick line: how much is taken on the whole device. The thin line: how much of it this program takes. When the thick line nears the top, unload the models or close other programs and tabs before the memory runs out.';
  }

  @override
  String openFailed(String error) {
    return 'Could not open: $error';
  }

  @override
  String get openingFolder => 'Taking the folder\'s files…';

  @override
  String get homeTaglinePhone => 'Comics translated on your phone';

  @override
  String get privacyLocalBadgePhone => 'On this device';

  @override
  String get screenOwnTabsHelp =>
      'Below is the same \"Recognition\" tab as for comics; here it changes the Screen Translator only. The translator is in the next tab, \"Translator\".';

  @override
  String get recoveryEvery => 'Copy unsaved work for a crash';

  @override
  String everySeconds(String n) {
    return 'Every $n s';
  }

  @override
  String everyMinutes(String n) {
    return 'Every $n min';
  }

  @override
  String get recoveryEveryHelp =>
      'Work not yet saved in a project is copied 5 seconds after the pages are opened and then this often. If the program closes by itself, the next start offers to restore it. More often: less is lost, a little more writing to the disk.';

  @override
  String get incognitoOn => 'Incognito';

  @override
  String get incognitoOff => 'Leave incognito';

  @override
  String get incognitoStart => 'Go incognito';

  @override
  String get incognitoBadge => 'Incognito is on';

  @override
  String get incognitoLeave => 'Leave and remove';

  @override
  String get incognitoOnBody =>
      'The program works as always. When you leave incognito, what was done meanwhile is removed: the pages opened and their copies, the history of the translator and of the Screen Translator, recent projects and languages, the log\'s lines. Settings and keys you change stay; projects you save and exports stay too. If the program closes by itself, the next start asks what to do with the session.';

  @override
  String incognitoOffBody(String pages) {
    return 'Open pages ($pages) close, and what was done in incognito is removed. Projects you saved and exports stay.';
  }

  @override
  String get incognitoCrashTitle => 'Incognito ended unexpectedly';

  @override
  String incognitoCrashBody(String time, String pages) {
    return 'The program closed during incognito (started $time). Its work is kept for now: $pages page(s). Restore it and stay incognito, or remove everything of that session?';
  }

  @override
  String incognitoCrashBodyNoWork(String time) {
    return 'The program closed during incognito (started $time). What was done in it is removed now.';
  }

  @override
  String get incognitoCrashRestore => 'Restore and stay incognito';

  @override
  String get incognitoCrashRemove => 'Remove all of it';

  @override
  String get workHelp => 'Help: work and safety';

  @override
  String get systemFont => 'System font';

  @override
  String get screenFont => 'Font of the translations';

  @override
  String get screenAutoFont => 'Match the original\'s font';

  @override
  String get screenAutoFontHelp =>
      'Each translation in the font of the chosen set most like its original\'s letters (the text is drawn in each font and compared by the letters\' shape). Off: the font above.';

  @override
  String get languageTemplate => 'A file to translate';

  @override
  String get languageTemplateFrom => 'Translate from';

  @override
  String get languageTemplateSaved =>
      'Saved. Give it to a chat AI to translate into your language, then load the answer with «Load a language».';

  @override
  String get languageLoad => 'Load a language';

  @override
  String languageLoadFailed(String why) {
    return 'The language was not loaded: $why';
  }

  @override
  String languageLoaded(String name, String taken, String left) {
    return '$name is on: $taken strings translated, $left left in the base language.';
  }

  @override
  String get languageOwnHelp =>
      'Your own language: «A file to translate» saves every string of the program in English or Russian, with what to keep, for a chat AI. Load its answer with «Load a language». A string it missed, or one that lost a name in curly braces, stays in the language it was made from. When the program gets new strings, «Missing strings» saves only those: load their translation and it is added to your language.';

  @override
  String get languageFirstTitle => 'Language';

  @override
  String get languageFirstHelp =>
      'Choose the program\'s language. It can be changed in Settings → General, and a language of your own can be added there.';

  @override
  String get orientationPortraitShort => 'Upright';

  @override
  String get orientationLandscapeShort => 'On its side';

  @override
  String languageMissing(String count) {
    return 'Missing strings ($count)';
  }

  @override
  String get backAgainToExit => 'Press Back again to close the program';

  @override
  String get fontSetManga => 'Manga';

  @override
  String get fontSetManhwa => 'Manhwa and webtoons';

  @override
  String get fontSetComics => 'Comics';

  @override
  String get fontSetScreen => 'Screen Translator';

  @override
  String get fontSetAll => 'All fonts';

  @override
  String get fontSetMatchFrom => 'Match from the set';

  @override
  String get fontSets => 'Font sets';

  @override
  String get fontSetsHelp =>
      'Matching the original\'s font looks only among the fonts of the chosen set. A set is your own list of fonts: for manga, manhwa, the Screen Translator — as you like. «All fonts» is every font of the program and the ones you added, except the effect fonts (texture, cracks, drips, pixels): matching never picks them by itself, but you can put them in a set of your own. Fewer fonts in a set also make matching faster.';

  @override
  String get fontSetNew => 'New set';

  @override
  String get fontSetName => 'Set name';

  @override
  String fontSetCount(String count) {
    return 'Fonts chosen: $count';
  }

  @override
  String get fontSetDelete => 'Delete the set';

  @override
  String get fontSetReset => 'Restore the built-in sets';

  @override
  String get fontSetResetConfirm =>
      'Restore the built-in sets? Your changes to them and your own sets will be gone.';

  @override
  String get fontSetPickAll => 'Select all';

  @override
  String get fontSetPickNone => 'Clear';

  @override
  String get fontSetEmpty => 'No fonts: all fonts are used';

  @override
  String get textCaseAsIs => 'As the translator gave it';

  @override
  String get textCaseLower => 'all small letters';

  @override
  String get screenPartTranslator => 'Translator';

  @override
  String get screenTranslatorUnused =>
      '\"From the picture\" is on: the recognition\'s chat or model reads and translates in one request, these settings are not used.';

  @override
  String get screenTranslatorTabHelp =>
      'The same translator settings as for comics; here they change the Screen Translator only. Connections, keys and the translator\'s model are shared.';

  @override
  String get hyphenMark => 'Hyphen sign';

  @override
  String get hyphenMarkHelp =>
      'What ends the first part of a broken word. Empty: \"-\".';

  @override
  String get screenHyphenateHelp =>
      'Long Russian words are broken by syllables with a sign. Off: words stay whole, the letters get smaller.';

  @override
  String get screenQuickColours => 'Quick plates:';

  @override
  String screenQuickSet(String n) {
    return 'Make these quick $n';
  }

  @override
  String get screenQuickReset => 'Dark and light again';

  @override
  String get screenQuickHelp =>
      'The two circles of the ball\'s menu and the first two choices above are quick plates: choose colours above and make them quick 1 or 2.';

  @override
  String get networkTitleImages => 'Send pictures over the network?';

  @override
  String sendsImagesWarning(String host) {
    return 'Sends pictures of the text off this computer: $host';
  }

  @override
  String get chatNoFrames =>
      'No frames on the pages: through a chat no text is searched for. Draw the frames, or find the text first (\"Find text\").';

  @override
  String chatSummary(int pages, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      pages,
      locale: localeName,
      other: '$pages pages',
      one: '$pages page',
    );
    String _temp1 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count lines',
      one: '$count line',
    );
    return '$_temp0 · $_temp1';
  }

  @override
  String chatSummaryPictures(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count pictures',
      one: '$count picture',
    );
    return ' · $_temp0';
  }

  @override
  String get chatSendToChat => 'Send to the chat';

  @override
  String get chatSendToChatHelp =>
      'The instructions and the pictures in one go: pick the chat app (ChatGPT, DeepSeek, Claude…) in the list.';

  @override
  String get chatCopyForChat => 'Copy for the chat';

  @override
  String get chatCopyForChatHelp =>
      'The instructions (as prompt.txt) and the pictures together: one Ctrl+V in the chat\'s field attaches everything.';

  @override
  String chatCopiedForChat(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count pictures',
      one: '1 picture',
      zero: 'no pictures',
    );
    return 'Copied: the instructions and $_temp0. Paste into the chat with Ctrl+V. If the chat does not take a .txt file, use \"Copy the instructions\".';
  }

  @override
  String get chatSent =>
      'Sent to the share list. Back here, paste the chat\'s answer below.';

  @override
  String get chatShareFailed => 'Could not open the share list.';

  @override
  String get chatZip => 'ZIP…';

  @override
  String get chatZipTooltip =>
      'Everything in one ZIP file: one upload instead of several files';

  @override
  String get chatZipTitle => 'Make a ZIP';

  @override
  String get chatZipHelp =>
      'Tick what to send. Not every chat opens a ZIP (ChatGPT does); for one that does not, press \"As files\": the same files without the archive.';

  @override
  String get chatZipPrompt => 'Instructions (prompt.txt)';

  @override
  String get chatZipText => 'Lines with labels (ALL.txt)';

  @override
  String get chatZipPictures => 'Pictures of the bubbles';

  @override
  String get chatZipPages => 'Whole pages';

  @override
  String get chatZipMake => 'Make';

  @override
  String get chatZipCopied =>
      'chat.zip is made and copied: paste it into the chat with Ctrl+V (it is also in the exchange folder).';

  @override
  String get chatZipMade => 'chat.zip is made: it is in the exchange folder.';

  @override
  String get chatMaximize => 'Full window';

  @override
  String get chatRestore => 'Smaller window';

  @override
  String modelProgress(String percent, String done, String total) {
    return '$percent % · $done of $total';
  }

  @override
  String get modelLinks => 'Links';

  @override
  String get modelLinksTooltip =>
      'Download the files yourself (in a browser) and import them';

  @override
  String modelLinksTitle(String name) {
    return 'Files of «$name»';
  }

  @override
  String get modelLinksHelp =>
      'If the download in the program fails, download each file in a browser from any of its addresses (they are the same file; the second and further ones are mirrors), then press «Import from disk» and pick the files. The program checks each file\'s checksum.';

  @override
  String get modelLinkMirror => 'mirror';

  @override
  String get modelLinkCopy => 'Copy the address';

  @override
  String get modelLinkOpen => 'Open in the browser';

  @override
  String get modelLinkCopied => 'Address copied';

  @override
  String memoryNeedStepwise(String need) {
    return 'The current settings need about $need (the app and the biggest network of a step: each step loads its own alone).';
  }

  @override
  String get unloadBetweenSteps => 'Unload models before the next step';

  @override
  String get unloadBetweenStepsHelp =>
      'For devices with little memory: only one step\'s network is in memory at a time. Slower: the models load again for every page.';

  @override
  String get unloadBetweenStepsInfo =>
      'Normally the networks of all steps (finding text, reading, translating, letter mask, cleaning) stay loaded together while pages are processed: the fastest, but their memory adds up. With this on, before each step the networks of the step before are unloaded, and the step loads its own. The memory needed is that of the biggest one, not of all together. Each page then loads its models anew, which takes seconds per step (more on a phone). Turn it on when the program closes by itself or the phone kills it for lack of memory.';

  @override
  String get transferPartTemplates => 'Settings templates';

  @override
  String get transferPartTemplatesHelp =>
      'Your saved templates (\"for manga\", \"for a game\"…): they join those on the other device; one of the same name is replaced.';

  @override
  String get chatContinue => 'Continue in a new chat';

  @override
  String get chatContinueTooltip =>
      'The conversation grew too long or you want another model: a short package carries the names and the tone into a new chat';

  @override
  String get chatContinueAskSummary => 'Ask the old chat for a summary';

  @override
  String get chatContinueAskSummaryHelp =>
      'Copies a request for the old chat: paste it there and put its answer below.';

  @override
  String get chatContinueSummaryField => 'The old chat\'s summary (optional)';

  @override
  String get chatContinueCopy => 'Copy the package';

  @override
  String get chatContinueCopied =>
      'The package is copied: paste it into the new chat.';

  @override
  String get chatContinueSummaryCopied =>
      'The request is copied: paste it into the old chat.';

  @override
  String chatContinueLead(String source, String target) {
    return 'We are continuing the translation of a comic from $source into $target; it was begun in another chat. Keep the names, terms and forms of address below and the tone of the lines already translated.';
  }

  @override
  String get chatContinueGlossary =>
      'Names and terms (original --> translation):';

  @override
  String get chatContinueLines =>
      'The last lines translated ([page] original --> translation):';

  @override
  String get chatContinueSummary =>
      'What happened so far (the old chat\'s summary):';

  @override
  String get chatContinueEnd => 'Answer only \"Ready\" and wait for the pages.';

  @override
  String get chatContinueSummaryRequest =>
      'We will continue this translation in a new chat. Write a short summary for it: the characters and how they address each other (formal or familiar, nicknames), the names and terms we settled on, and what happened in the last scenes. No more than 15 lines.';

  @override
  String get offlineCheckTarget => 'Into';

  @override
  String get offlineCheckAnySource =>
      'From any language: the network recognises it itself.';

  @override
  String get memoryTightPhone =>
      'It needs more than is free now. What may happen: the phone closes other apps in the background and reads parts of the networks from storage again, so the work goes slower. Close other apps, turn on \"Unload models before the next step\" or choose a simpler level.';

  @override
  String get memoryShortPhone =>
      'Almost all of the phone\'s memory. What may happen: the work goes very slowly, and Android may close the app for lack of memory. Turn on \"Unload models before the next step\" or choose a simpler level.';

  @override
  String get modelsExport => 'Export models…';

  @override
  String get modelsExportTitle => 'Export models';

  @override
  String get modelsExportHelp =>
      'The ticked models go into one ZIP. On another computer or phone, \"Import from disk\" installs them from it without downloading. Keep it as your own copy too, in case a model is no longer offered.';

  @override
  String modelsExportTotal(String size) {
    return 'Size: $size';
  }

  @override
  String modelsExportProgress(int done, int total) {
    return 'Files written: $done of $total';
  }

  @override
  String get modelsExportGo => 'Export';

  @override
  String modelsExportSaved(String path) {
    return 'Saved: $path';
  }

  @override
  String get modelsExportShared =>
      'The ZIP is ready: choose in the share list where it goes (Files, Telegram…).';

  @override
  String modelsExportFailed(String error) {
    return 'Could not export: $error';
  }

  @override
  String get readerOpen => 'Read on the whole screen (Esc: back)';

  @override
  String readerPage(int page, int count) {
    return 'Page $page of $count';
  }

  @override
  String get modelUncensoredMedium =>
      'Offline translation «Medium» without softening, 18+ (Qwen3.5-2B abliterated)';

  @override
  String get modelUncensoredHigh =>
      'Offline translation «High» without softening, 18+ (Qwen3.5-9B abliterated)';

  @override
  String get modelUncensoredInfo =>
      'Qwen3.5 with the refusals taken out (huihui-ai): it keeps swearing, insults and rough scenes as strong as in the original, where Index-Translate softens them. Used when \"Without softening (18+)\" is on in the offline translator. Apache-2.0.';

  @override
  String get memoryDetails => 'Memory in detail';

  @override
  String get memoryDetailsOpen => 'Memory in detail…';

  @override
  String get memoryDetailsHelp =>
      'Pick how far back to look, or type minutes (up to a day). The marks show what happened: a model loaded or unloaded, a translation started or ended.';

  @override
  String memorySpanMinutes(int n) {
    return '$n min';
  }

  @override
  String memorySpanHours(int n) {
    return '$n h';
  }

  @override
  String get memorySpanOwn => 'Own, min';

  @override
  String get memoryPointHint =>
      'Point at the graph (or touch it) to see the values at that moment.';

  @override
  String memoryPoint(String time, String device, String app) {
    return '$time: the device took $device, the program $app';
  }

  @override
  String get memoryPeakTitle => 'Peak of this span';

  @override
  String memoryPeakDevice(String mb, String time) {
    return 'Device: $mb at $time';
  }

  @override
  String memoryPeakApp(String mb, String time) {
    return 'Program: $mb at $time';
  }

  @override
  String get memoryPartsTitle => 'What the memory is made of now';

  @override
  String memoryPartTotal(String mb) {
    return 'All the memory: $mb';
  }

  @override
  String memoryPartUsed(String mb) {
    return 'Taken on the whole device: $mb';
  }

  @override
  String memoryPartApp(String mb) {
    return 'Taken by this program: $mb';
  }

  @override
  String memoryPartCached(String mb) {
    return 'Files held in memory (models of llama.cpp among them): $mb';
  }

  @override
  String memoryPartSwap(String used, String total) {
    return 'Swap / compressed memory: $used of $total';
  }

  @override
  String get memoryPartsHelp =>
      'Files held in memory are given back by the system when another program needs room, then read from storage again: that is why a big model may leave much \"free\" memory.';

  @override
  String get memoryMarksTitle => 'What happened';

  @override
  String memoryMarkLoaded(String name) {
    return 'loaded: $name';
  }

  @override
  String get memoryMarkUnloaded => 'models unloaded';

  @override
  String get memoryMarkPressure => 'short of memory: models unloaded';

  @override
  String get memoryMarkRunStart => 'translation started';

  @override
  String get memoryMarkRunEnd => 'translation ended';

  @override
  String get memoryCopySummary => 'Copy the summary (for a bug report)';

  @override
  String get memorySummaryCopied => 'The summary is copied.';

  @override
  String memorySummaryHead(int n) {
    return 'Memory, the last $n min:';
  }

  @override
  String get ownModelsTitle => 'Own models (GGUF)';

  @override
  String get ownModelsHelp =>
      'Any model of llama.cpp in the GGUF format: add the .gguf file with \"Import from disk…\" above, then use it for the offline translation.';

  @override
  String get ownModelsHowTo =>
      'Where to get one, how to make your own, settings';

  @override
  String get ownModelsNone => 'None yet.';

  @override
  String get ownModelUse => 'Use for translation';

  @override
  String ownModelUsed(String name) {
    return 'The offline translator now uses $name.';
  }

  @override
  String ownModelDeleteAsk(String name) {
    return 'Delete $name from this device?';
  }

  @override
  String get ownModelsRefresh => 'Refresh the list';

  @override
  String get screenHistoryErrors => 'Errors too';

  @override
  String get screenHistoryErrorsHelp =>
      'A reading that failed is kept with its error, to look at later.';

  @override
  String get ownModelPick => 'Choose a model';

  @override
  String get ownModelBrowse => 'Choose a file on the disk…';

  @override
  String get offlineParamsChanged =>
      'Saved. The next translation uses it (the network loads again with the new settings).';

  @override
  String get chatOnlyTranslation => 'Translation only';

  @override
  String get chatOnlyTranslationHelp =>
      'Reading and translating in one message: the chat writes only the translation of each piece, without the original before it. A shorter answer, fewer tokens; the pieces keep the text they had.';

  @override
  String get keyStatusHowTo =>
      'Key details (balance, limit): the program knows how to ask OpenRouter and DeepSeek. For another server, add a request of your own in \"Request template\" above: the address of its key page and the fields of the answer to show.';

  @override
  String modelTimeLeft(String time) {
    return '$time left';
  }

  @override
  String durationHours(String h, String m) {
    return '$h h $m min';
  }

  @override
  String durationMinutes(String m) {
    return '$m min';
  }

  @override
  String durationSeconds(String s) {
    return '$s s';
  }

  @override
  String get modelsShare => 'Move to a shared folder…';

  @override
  String get modelsShareHelp =>
      'On the phone the models are in the program\'s own folder, which file managers cannot open. \"Move to a shared folder\" puts them into ComicTranslateScreen/models in the internal storage: seen in any file manager and from a computer over USB, so a model can be deleted or copied by hand. It needs \"All files access\".';

  @override
  String modelsShareAsk(String path, String size) {
    return 'The models ($size) go to $path. The next screen asks for \"All files access\": the program needs it to read models there. Moving takes a while.';
  }

  @override
  String get modelsBackToApp => 'Back into the program';

  @override
  String modelsBackAsk(String size) {
    return 'The models ($size) go back into the program\'s own folder (not seen in file managers).';
  }

  @override
  String get modelsMove => 'Move';

  @override
  String get modelsShareAccess =>
      'Turn on \"All files access\" for Comic Translate Screen on the page that opened, come back and press Ready.';

  @override
  String get ready => 'Ready';

  @override
  String get modelsShareNoAccess =>
      'No access to all files: the models stay where they are.';

  @override
  String modelsMoving(String done, String total) {
    return 'Files moved: $done of $total';
  }

  @override
  String modelsShareDone(String path) {
    return 'The models are in $path.';
  }

  @override
  String get modelsBackDone => 'The models are back in the program\'s folder.';

  @override
  String modelsMoveFailed(String error) {
    return 'Could not move the models: $error';
  }

  @override
  String get keyRequestEdit =>
      'Write my own requests (model list, key details)…';

  @override
  String get panelZoom => 'the view buttons';

  @override
  String get idleUnload => 'Unload unused models after';

  @override
  String get idleUnloadNever => 'Never';

  @override
  String idleUnloadMinutes(int n) {
    return '$n min';
  }

  @override
  String idleUnloadDefault(String choice) {
    return '$choice (default here)';
  }

  @override
  String get idleUnloadHelp =>
      'Models stay in memory between pages and readings of the screen so the next one starts at once; after this long without work they are released. Never while something is being translated.';

  @override
  String get idleUnloadInfo =>
      'Any work (a page, a reading of the screen) starts the count again. The next work after an unload waits for the models to load again (a few seconds, longer for big offline models). By default 3 minutes on a phone and 10 on a computer. \"Never\": the models stay until the program closes or \"Unload models\" is pressed.';

  @override
  String get settingsInterface => 'Interface';

  @override
  String get settingsDiagnostics => 'Diagnostics and bug reports';

  @override
  String get screenSpendTitle => 'Spend of the screen';

  @override
  String screenSpendLine(String requests, String tokens) {
    return 'This session: $requests requests · $tokens tokens';
  }

  @override
  String screenSpendThinking(String thinking) {
    return '$thinking of them went to the model\'s thinking: set \"Thinking\" to Off in the server\'s settings to save them.';
  }

  @override
  String get screenSpendNone =>
      'Nothing spent since the Screen Translator was turned on.';

  @override
  String get screenSpendOff =>
      'The spend of a session is counted while the Screen Translator is on.';

  @override
  String get screenMaxTokens => 'Longest answer to one reading (tokens)';

  @override
  String get screenMaxTokensOff => 'As in the model\'s settings';

  @override
  String get screenMaxTokensHelp =>
      'Holds what one reading of the screen may cost. About 2000 is enough for a screen of text; a model that thinks stops here instead of spending thousands. Translations cut short: raise it.';

  @override
  String get screenMaxTokensInfo =>
      'Applies to the models by key the screen uses (the reading model and the translator); a lower limit of their own settings stays. A token is about 3–4 letters of English, 2–3 of Russian. Requests already under way finish as they began.';

  @override
  String get keyStatusFull => 'All details, full screen';

  @override
  String keyStatusFullTitle(String host) {
    return 'Key details · $host';
  }

  @override
  String get keyStatusRawTitle => 'The server\'s whole reply (the key hidden)';

  @override
  String get keyStatusRawNone => 'The server\'s reply was not kept.';

  @override
  String get keyStatusCopy => 'Copy all';

  @override
  String get keyStatusCopied => 'Key details copied (without the key).';

  @override
  String reportThinking(String thinking, String all) {
    return 'The model spent $thinking of its $all answer tokens thinking: they are paid like the answer. Set \"Thinking\" to Off in the translator\'s settings to save them.';
  }

  @override
  String get screenKeyStatus => 'Key details (balance)';

  @override
  String get screenKeyStatusHelp =>
      'Asks the service of the screen\'s model about its key: balance, limit. The answer stays here; press again to ask anew.';

  @override
  String get screenKeyButton => '\"Key details\" button on the ball\'s menu';

  @override
  String get screenKeyButtonHelp =>
      'The balance of the key without opening the settings. Shown when the service of the screen\'s model can tell it (OpenRouter, DeepSeek).';

  @override
  String get keepSentPictures => 'Keep the pictures sent to models';

  @override
  String get keepSentPicturesHelp =>
      'In the history of requests: exactly what the model got (the frame, the sheet of bubbles, the page) — to see why a translation went wrong. Off by default.';

  @override
  String get keepSentPicturesInfo =>
      'The pictures are kept on this device as they went (cut, shrunk, compressed), beside the history of requests, and go away with their requests (the last 100). They are never put into a bug report. \"Clear history\" and \"Clear data…\" delete them too. Turning it on starts the models\' worker anew.';

  @override
  String historyPictures(int count) {
    return 'Pictures sent ($count)';
  }

  @override
  String get historyPictureGone => 'The picture is no longer kept';

  @override
  String get cleanupSentPictures =>
      'Pictures sent to models (history of requests)';

  @override
  String get pageArrows => 'Page arrows on this bar';

  @override
  String get chatEveryLabel => 'New sheet every';

  @override
  String get chatEveryApply => 'Set';

  @override
  String get chatEveryUnit => 'pieces';

  @override
  String get blockNumbersTip =>
      'Pick bubbles by their numbers, e.g. 1,5-8,10, and press Enter.';

  @override
  String blockNumbersWrong(String part, String count) {
    return 'Did not understand \"$part\": the page has $count bubbles';
  }

  @override
  String get chatZipFiles => 'As files';

  @override
  String get chatZipFilesHelp =>
      'The same files without the archive, for a chat that does not open ZIP';

  @override
  String chatFilesCopied(int count) {
    return '$count files copied: paste them into the chat with Ctrl+V.';
  }

  @override
  String get readerThumbnails => 'All pages';

  @override
  String get readerMode => 'How pages turn';

  @override
  String get readerModePages => 'Left to right';

  @override
  String get readerModeRtl => 'Right to left (manga)';

  @override
  String get readerModeStrip => 'One long strip (manhwa)';

  @override
  String get screenCutOff =>
      'the answer stopped at its length limit: raise \"Longest answer to one reading\" in the screen settings, or read a smaller area. Thinking models spend that length on thinking too.';

  @override
  String shelfShort(String count) {
    return 'Shelf ($count)';
  }

  @override
  String get navigatorShort => 'Mini view';

  @override
  String get readerShort => 'Read';

  @override
  String get levelBiggerThanDevice => 'more than this device\'s memory';

  @override
  String get settingsHistory => 'History';

  @override
  String get historyRequestsTitle => 'Requests to translators and models';

  @override
  String historyRequestsCount(String count) {
    return 'In the history: $count requests';
  }

  @override
  String historyPicturesKept(String count, String size) {
    return 'Kept pictures: $count, $size';
  }

  @override
  String get historyScreenTitle => 'Screen Translator';

  @override
  String get historyScreenHelp =>
      'What the Screen Translator read and translated, with search, is on the Screen side of the settings.';

  @override
  String get historyScreenOpen => 'Screen history';

  @override
  String get historyLinkHelp =>
      'The requests, the kept pictures and their clearing are in the History section.';

  @override
  String get readLevelNoVl =>
      'PaddleOCR-VL is not downloaded. High can still use the Medium readers. Ultra uses the base reader.';

  @override
  String get readLevelGetVl => 'Download in Models';

  @override
  String get readLevelNoVlHere =>
      'PaddleOCR-VL is unavailable on this device. High can still use the Medium readers. Ultra uses the base reader.';

  @override
  String memoryNeedLearned(String mb, String estimate) {
    return 'Memory needed: $mb, as the last run with these models took (estimate: $estimate)';
  }

  @override
  String get chatAutoTerms =>
      'Add by themselves on Apply (the next parts get them)';

  @override
  String get chatSite => 'Chat';

  @override
  String get chatSiteNone => 'Not said';

  @override
  String get chatMaxPictures => 'Pictures at once';

  @override
  String chatTooManyPictures(int count, int max) {
    return '$count pictures in the request, and the chat takes $max at once: send it in parts (Pages at a time) or on bigger sheets.';
  }

  @override
  String chatNoZip(String chat) {
    return '$chat does not take a ZIP: send the pictures and the text as files.';
  }

  @override
  String get chatProfilesTitle => 'Chats';

  @override
  String get chatProfilesHelp =>
      'How many pictures each chat takes in one message and whether it takes a ZIP: the window warns when a request has more. The ready numbers are the free plans as known in 2025–2026; sites change them, correct them here.';

  @override
  String get chatProfileName => 'Name';

  @override
  String get chatProfileNoCheck => '0: do not check';

  @override
  String get chatProfileZip => 'Takes a ZIP';

  @override
  String get chatProfileDelete => 'Delete';

  @override
  String get chatProfileAdd => 'Add a chat';

  @override
  String get chatProfilesReady => 'Bring back the ready ones';

  @override
  String chatProfileLabel(String name, int count) {
    return '$name (up to $count pictures)';
  }

  @override
  String get proofreadMenu => 'Proofread with a chat…';

  @override
  String get proofreadTitle => 'Proofread with a chat';

  @override
  String get proofreadHelp =>
      'Copy the instructions to another chat: it gets the originals and the translation and answers only with corrections by label. Paste its answer here and take the corrections you agree with, one by one. The picked pages go (all of them when fewer than two are picked).';

  @override
  String get proofreadNothing => 'No translated bubbles on these pages yet.';

  @override
  String proofreadLines(int count) {
    return 'Lines: $count';
  }

  @override
  String get proofreadCopied => 'Copied: paste it into the chat.';

  @override
  String get proofreadAnswer => 'The chat\'s answer';

  @override
  String proofreadFound(int count) {
    return 'Corrections: $count';
  }

  @override
  String proofreadWas(String text) {
    return 'Was: $text';
  }

  @override
  String proofreadApply(int count) {
    return 'Take ($count)';
  }

  @override
  String proofreadApplied(int count) {
    return 'Corrections taken: $count';
  }

  @override
  String get needsArchiveToolPhone =>
      'a real RAR or 7z archive does not open on a phone: unpack it into a folder with any archiver app and add the pictures, or pack them into a ZIP (CBZ)';

  @override
  String get recentProjectsMenu => 'Projects…';

  @override
  String get projectsWindowTitle => 'Projects';

  @override
  String get projectsOpenOther => 'Open another project…';

  @override
  String get projectsFind => 'Find by name or folder (Ctrl+F)';

  @override
  String get projectsNothingFound => 'No project matches';

  @override
  String projectsAll(int count) {
    return 'All recent projects ($count)';
  }

  @override
  String projectPages(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count pages',
      one: '$count page',
    );
    return '$_temp0';
  }

  @override
  String get dataFolderHint =>
      'Everything the program downloads and keeps is in its folder. You can keep some of it (projects, models…) in a folder of your own, to see and manage it in a file manager.';

  @override
  String get dataFolderChange => 'Change…';

  @override
  String get dataFolderBack => 'Back to the standard one';

  @override
  String dataFolderChosen(String path) {
    return 'Your folder. The standard one: $path';
  }

  @override
  String get dataFolderMoveTitle => 'Move the program\'s data?';

  @override
  String dataFolderMoveBody(String size, String to, String from) {
    return '$size will be copied to “$to”. The program then starts again from that folder, and the old one ($from) is emptied. Your API keys stay.';
  }

  @override
  String dataFolderUseBody(String to, String from) {
    return '“$to” already holds the program\'s data (settings): the program starts again and takes them. The current data stay in “$from”.';
  }

  @override
  String get dataFolderMoveButton => 'Move and restart';

  @override
  String get dataFolderUseButton => 'Restart with it';

  @override
  String dataFolderMoving(String done, String total) {
    return 'Copying: $done of $total';
  }

  @override
  String get dataFolderSame => 'That is the folder in use.';

  @override
  String get dataFolderNested =>
      'One folder cannot be inside the other: choose another.';

  @override
  String get dataFolderNotWritable => 'This folder cannot be written to.';

  @override
  String dataFolderMoveFailed(String error) {
    return 'Could not move: $error. Everything stays as it was.';
  }

  @override
  String get projectsShowAll => 'All projects';

  @override
  String get projectsEmpty =>
      'No projects yet. Open pages and save the work (Ctrl+S): the project appears here.';

  @override
  String get projectsOrder => 'Sort';

  @override
  String get projectsOrderRecent => 'Date opened';

  @override
  String get projectsOrderModified => 'Date modified';

  @override
  String get projectsOrderName => 'Name';

  @override
  String get projectsOrderSize => 'Size';

  @override
  String get projectsViewGrid => 'Cards';

  @override
  String get projectsViewList => 'List';

  @override
  String get projectsFolder => 'Projects folder';

  @override
  String projectsForgetMissing(int count) {
    return 'Remove not found ($count)';
  }

  @override
  String projectsShown(int shown, int count) {
    return '$shown of $count';
  }

  @override
  String get projectOpenNow => 'Open now';

  @override
  String get projectNotRecent => 'In the projects folder';

  @override
  String get projectRename => 'Rename…';

  @override
  String get projectRenameTitle => 'Project name';

  @override
  String get projectNameTaken => 'A project of that name already exists';

  @override
  String get projectNameEmpty => 'Type a name';

  @override
  String get projectDuplicate => 'Make a copy';

  @override
  String projectCopied(String name) {
    return 'Copy made: $name';
  }

  @override
  String get projectDelete => 'Delete…';

  @override
  String projectDeleteTitle(String name) {
    return 'Delete the project $name?';
  }

  @override
  String get projectDeleteBin =>
      'The file goes to the Recycle Bin; it can be put back from there.';

  @override
  String get projectDeleteForever =>
      'The file is deleted for good and cannot be brought back.';

  @override
  String projectDeleted(String name) {
    return 'Project deleted: $name';
  }

  @override
  String projectActionFailed(String error) {
    return 'Could not do it: $error';
  }

  @override
  String get projectBusyHint =>
      'Close this project first (open another one or start new work)';

  @override
  String get projectMenu => 'Project actions';

  @override
  String get dataFolderHintAndroid =>
      'Move the data to the phone\'s shared storage (the ComicTranslateScreen folder): a file manager shows them, and they stay after the program is uninstalled. The history and chats become visible to apps that also have \"All files access\"; the API keys stay in the phone\'s protected storage.';

  @override
  String get dataFolderToShared => 'Move to shared storage';

  @override
  String get dataFolderToApp => 'Back into the program\'s storage';

  @override
  String get dataFolderNeedsAccess =>
      'This needs \"All files access\". The system setting opens: turn the access on, come back and press the button again.';

  @override
  String get dataFolderGiveAccess => 'Give access';

  @override
  String dataFolderUnreachable(String path) {
    return 'No access to the folder $path: the program works from its standard folder meanwhile. Give \"All files access\" and restart the program.';
  }

  @override
  String get dataFolderRestart => 'Restart';

  @override
  String dataFolderOwnAndroid(String path) {
    return 'Shared storage. The program\'s own storage: $path';
  }

  @override
  String uninstallChosenStays(String path) {
    return 'The folder $path stays: delete it in a file manager if it is no longer needed.';
  }

  @override
  String get projectsTabRecent => 'Recent';

  @override
  String get projectsTabFolders => 'Folders';

  @override
  String get projectsTabAll => 'All';

  @override
  String get projectsPinned => 'Pinned';

  @override
  String get projectsRecentOpened => 'Recently opened';

  @override
  String get projectPin => 'Pin to the top';

  @override
  String get projectUnpin => 'Unpin';

  @override
  String get projectMove => 'Move to a folder…';

  @override
  String get projectMoveTitle => 'Move to a folder';

  @override
  String get projectMoveButton => 'Move';

  @override
  String projectMoved(String folder) {
    return 'Moved to $folder';
  }

  @override
  String get folderHere => 'It is here now';

  @override
  String get folderNew => 'New folder…';

  @override
  String get folderNewTitle => 'New folder';

  @override
  String get folderRenameTitle => 'Folder name';

  @override
  String folderDeleteTitle(String name) {
    return 'Delete the folder $name?';
  }

  @override
  String folderDeleteBody(int count) {
    return 'Projects in it, subfolders included: $count. They go with it.';
  }

  @override
  String get folderHasOpenProject =>
      'The project open now is in this folder: close it first (open another one or start new work).';

  @override
  String folderProjects(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count projects',
      one: '$count project',
      zero: 'no projects',
    );
    return '$_temp0';
  }

  @override
  String get folderHasFolders => 'folders inside';

  @override
  String get folderEmpty =>
      'Nothing here yet. Move a project in with its menu (Move to a folder…) or drag it onto the folder.';

  @override
  String get folderUp => 'Up a folder';

  @override
  String get folderMenu => 'Folder actions';

  @override
  String get projectSaveFolder => 'Folder';

  @override
  String get dataFolderProgram => 'Program folder';

  @override
  String get dataFolderMine => 'Your folder';

  @override
  String get dataFolderChoose => 'Choose what to keep in your folder…';

  @override
  String get dataGroupsTitle => 'What to keep in your folder';

  @override
  String get dataGroupsPick => 'Choose a folder…';

  @override
  String get dataGroupsHint =>
      'What is ticked is kept in your folder and stays there even when the program is uninstalled. The rest works in the program\'s folder and goes with the program.';

  @override
  String get dataGroupProjects => 'Projects';

  @override
  String get dataGroupProjectsHelp => 'Saved projects with their folders';

  @override
  String get dataGroupModels => 'Models';

  @override
  String get dataGroupModelsHelp =>
      'Downloaded neural networks: the heaviest part';

  @override
  String get dataGroupUserFiles => 'Your files';

  @override
  String get dataGroupUserFilesHelp =>
      'Added fonts, program languages, settings templates, the icon';

  @override
  String get dataGroupHistory => 'History and chats';

  @override
  String get dataGroupHistoryHelp =>
      'Translation history, chats, the exchange with a chat, the spending count';

  @override
  String get dataGroupSettings => 'Settings';

  @override
  String get dataGroupSettingsHelp =>
      'All the program\'s settings (API keys are kept apart, in the protected storage)';

  @override
  String get dataGroupService => 'Service files';

  @override
  String get dataGroupServiceHelp =>
      'Logs, cache, copies kept for after a crash';

  @override
  String dataGroupModelsApart(String path) {
    return 'The models are in a folder of their own already: $path';
  }

  @override
  String get dataGroupExisting =>
      'Your folder has this already: it stays, what comes goes next to it';

  @override
  String dataGroupsCopy(String size) {
    return 'To copy: $size. Then the program restarts, and the old copies are deleted.';
  }

  @override
  String get dataGroupsNothing => 'Nothing changes';

  @override
  String get dataGroupsHistoryAndroid =>
      'The history and chats become visible to apps that also have \"All files access\". The API keys do not go there.';

  @override
  String get dataGroupsApply => 'Move and restart';

  @override
  String get dataGroupsNoFolder => 'Choose a folder first';

  @override
  String dataFolderUnreachableDesktop(String path) {
    return 'The folder $path cannot be reached (a drive taken out?): its data are taken from the program\'s folder meanwhile.';
  }

  @override
  String get projectSaveTitle => 'Save the project';

  @override
  String projectDefaultName(String date) {
    return 'Project $date';
  }

  @override
  String get dataFolderPlainOnly =>
      'Choose a plain folder of the phone\'s storage or of a memory card (not a cloud or a collection)';

  @override
  String get projectsAscending => 'Ascending';

  @override
  String get projectsDescending => 'Descending';

  @override
  String get dataWhereTitle => 'What is kept where';

  @override
  String get dataWhereApart => 'Models folder';

  @override
  String get settingsStorage => 'Storage';

  @override
  String get storageLink => 'Where the data are kept: Storage';

  @override
  String get storageHint =>
      'Where the program keeps its data and how much room they take. Each group can be kept in a folder of your own, and stays there even when the program is uninstalled; the rest is in the program\'s folder and goes with it. Moving is safe: if the program is closed or the device goes off on the way, the data stay where they were.';

  @override
  String get storageSpace => 'Room';

  @override
  String storageUsed(String size) {
    return 'The program keeps: $size';
  }

  @override
  String storageFree(String size) {
    return 'Free on the disk: $size';
  }

  @override
  String get storageAccessYes =>
      '\"All files access\": given (needed for folders of the shared storage)';

  @override
  String get storageAccessNo =>
      '\"All files access\": not given. It is needed to keep data in folders of the shared storage.';

  @override
  String storageGroupIn(String path) {
    return 'Your folder: $path';
  }

  @override
  String get storageGroupHome => 'In the program\'s folder';

  @override
  String storageGroupModelsApart(String path) {
    return 'Models folder (Settings → Models): $path';
  }

  @override
  String storageUnreachable(String path) {
    return 'The folder $path cannot be reached: its data are taken from the program\'s folder meanwhile.';
  }

  @override
  String get storageMove => 'Move to a folder…';

  @override
  String get storageMoveHome => 'Back to the program\'s folder';

  @override
  String get storageOpen => 'Open the folder';

  @override
  String get storageClear => 'Clear…';

  @override
  String get storageGroupMenu => 'Group actions';

  @override
  String get storageGoModels => 'Go to Models';

  @override
  String storageSelected(int count) {
    return 'Ticked: $count';
  }

  @override
  String get storageMoveSelected => 'Move the ticked ones…';

  @override
  String get storageHomeSelected => 'Ticked ones back to the program\'s folder';

  @override
  String get storageAllHome => 'Everything back to the program\'s folder';

  @override
  String get storageMoreCleanup => 'Detailed clean-up…';

  @override
  String get storageFolders => 'Folders';

  @override
  String storageFolderHolds(String groups) {
    return 'Kept here: $groups';
  }

  @override
  String storageWhereTitle(String groups) {
    return 'Where to move: $groups';
  }

  @override
  String get storageUsedFolders => 'Folders chosen already';

  @override
  String get storageOtherFolder => 'Another folder…';

  @override
  String storageNoRoom(String need, String free, String folder) {
    return 'Not enough room in $folder: $need needed, $free free.';
  }

  @override
  String get storageConfirmSafe =>
      'The program restarts afterwards. If it is closed or the device goes off on the way, the data stay where they were, and the unfinished copies go at the next start.';

  @override
  String storageClearTitle(String group) {
    return 'Clear $group?';
  }

  @override
  String storageClearSize(String size) {
    return 'To delete: $size. This cannot be undone.';
  }

  @override
  String get storageClearService =>
      'Logs, runs, reports and the cache. The copy kept for after a crash and the pages open now stay.';

  @override
  String get storageClearHistory =>
      'The translation history, the chats, the exchange with a chat and the spending count.';

  @override
  String get storageClearUserFiles =>
      'Added fonts, your languages of the program, settings templates and your icon.';

  @override
  String storageClearType(String word) {
    return 'To delete every project, type the word $word';
  }

  @override
  String storageCleared(String size) {
    return 'Freed: $size';
  }

  @override
  String get storageNothing => 'Nothing to delete here';

  @override
  String get dataFolderInsideData =>
      'This folder is inside the program\'s data (the projects folder, say): choose another one.';
}
