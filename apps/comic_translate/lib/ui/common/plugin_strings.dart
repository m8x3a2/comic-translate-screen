/// Interface-language words for plugin names and settings. Plugins describe
/// themselves in English; translations live here by plugin id, and anything
/// missing (a new plugin) is shown in English.
library;

import 'package:ct_core/ct_core.dart';
import 'package:flutter/widgets.dart';

const _pagesInfo =
    'Считаются только страницы с текстом; страницы разных глав (разные архивы и папки) вместе не уходят. '
    'У каждой строки метка вида 02-005 (страница 2, пузырь 5) — по ней модель видит, где кончается страница. '
    'Если включено «Отправлять картинку страницы», уходят картинки всех страниц запроса: это дороже, и модель '
    'должна уметь видеть картинки. Если «Наибольшая длина ответа» не менялась (5000), для нескольких страниц '
    'программа сама просит до 16000 (меньше, если сервер не разрешает). Если ответ всё равно обрывается — '
    'увеличьте её (в «Дополнительно»).';

const _resendInfo =
    'Модели иногда пропускают пузыри, особенно на длинных страницах. Тогда программа отправляет ещё один '
    'короткий запрос только с пропущенными. Пузырь, который и после этого остался без перевода, сохраняет '
    'оригинальный текст на картинке (его не стирают) и помечен «нет перевода» в панели «Текст» и в отчёте.';

const _ru = <String, String>{
  'rtdetr_v2': 'RT-DETR-v2 (текст и пузыри комиксов)',
  'rtdetr_v2.desc': 'Находит пузыри и области с текстом; работает на компьютере.',
  'rtdetr_v2.confidence': 'Порог уверенности',
  'rtdetr_v2.confidence.help': 'Находки с меньшей оценкой отбрасываются.',
  'rtdetr_v2.confidence.info':
      'Насколько программа должна быть уверена, что нашла текст (от 0,05 до 0,95). Меньше — найдёт больше, '
      'но может принять рисунок за текст. Больше — пропустит бледный или мелкий текст. Обычно 0,3.',
  'ppocr_lines': 'PP-OCR, строки текста (сайты, игры)',
  'ppocr_lines.desc':
      'Находит строки обычного текста, а не только пузыри: скриншоты, сайты, игры, новеллы. Работает на компьютере.',
  'ppocr_lines.box_threshold': 'Порог уверенности',
  'ppocr_lines.box_threshold.help': 'Строки с меньшей оценкой отбрасываются.',
  'ppocr_lines.box_threshold.info':
      'Насколько программа должна быть уверена, что нашла строку текста (от 0,2 до 0,9). Меньше — найдёт '
      'бледный текст, но может принять узор за текст. Больше — пропустит мелкие и бледные строки. Обычно 0,5.',
  'default': 'По умолчанию (PaddleOCR, manga-ocr для японского)',
  'default.desc': 'Сам выбирает лучшую локальную модель для языка оригинала.',
  'ppocr': 'PaddleOCR',
  'ppocr.desc': 'Распознаёт текст на компьютере моделями PP-OCR (по маленькой модели на письменность).',
  'manga_ocr': 'manga-ocr (японский)',
  'manga_ocr.desc': 'Японское распознавание, обученное на манге; читает блок целиком. Работает на компьютере.',
  'windows_ocr': 'Распознавание Windows (встроенное)',
  'windows_ocr.desc':
      'Встроено в Windows, скачивать ничего не нужно. Хуже PaddleOCR на стилизованных шрифтах и не читает '
      'вертикальный текст. Нужен языковой пакет распознавания для языка оригинала.',
  'windows_ocr.min_text_height': 'Увеличивать текст меньше (px)',
  'windows_ocr.min_text_height.help':
      'Мелкий текст увеличивается перед распознаванием; Windows плохо читает текст '
      'меньше примерно 20 px.',
  'openrouter_ocr': 'Нейросеть по ключу: OpenRouter',
  'openrouter_ocr.desc':
      'Пузыри читает языковая модель, которая видит картинки, через OpenRouter (openrouter.ai): туда уходят '
      'картинки пузырей каждой страницы. Ключ — тот же, что у переводчика OpenRouter.',
  'openrouter_ocr.model': 'Модель',
  'openrouter_ocr.model.help':
      'Модель, которая видит картинки (в списке они отмечены), например google/gemini-2.5-flash.',
  'openrouter_ocr.api_key': 'Ключ API',
  'openrouter_ocr.api_key.help': 'Тот же ключ, что у переводчика OpenRouter: указали один раз — работает для обоих.',
  'openrouter_ocr.resend_missing': 'Досылать недостающее',
  'openrouter_ocr.resend_missing.help': 'Если в ответе нет текста части пузырей — один раз спросить только про них.',
  'openrouter_ocr.max_tokens': 'Наибольшая длина ответа (токены)',
  'openrouter_ocr.max_tokens.help': 'Хватает на текст нескольких страниц.',
  'openrouter_ocr.timeout': 'Время ожидания (секунды)',
  'openrouter_ocr.timeout.help': 'Сколько ждать ответа на один запрос.',
  'openrouter_ocr.together': 'Распознавать и переводить одним запросом',
  'openrouter_ocr.together.help': 'Модель, которая читает, сразу и переводит: один запрос вместо двух, и она видит картинки, пока переводит. Выключено — только читает, переводит выбранный переводчик.',
  'openrouter_ocr.only_translation': 'Только перевод, без оригинала',
  'openrouter_ocr.only_translation.help':
      'Вместе с «одним запросом»: модель пишет только перевод, без распознанного текста — ответ короче, '
      'токенов меньше. Оригинал пузыря тогда пустой (⋯): по нему не работают словарь и поиск.',
  'openrouter_ocr.page_pictures': 'Отправлять и всю страницу',
  'openrouter_ocr.page_pictures.help':
      'При «одним запросом»: картинка всей страницы показывает, что происходит и кто говорит (дороже).',
  'openrouter_ocr.max_blocks': 'Пузырей в одном запросе',
  'openrouter_ocr.max_blocks.help':
      'Страницы идут вместе, пока не наберётся столько пузырей; страница, где их больше, уходит частями.',
  'openrouter_ocr.max_pictures': 'Картинок в одном запросе',
  'openrouter_ocr.max_pictures.help':
      'Листы с пузырями (и целые страницы); если больше — часть уходит другим запросом.',
  'openai_compatible_ocr': 'Нейросеть по ключу: свой сервер',
  'openai_compatible_ocr.desc':
      'Пузыри читает языковая модель, которая видит картинки, через любой OpenAI-совместимый сервер (локальный '
      'LM Studio / Ollama, OpenAI и другие).',
  'openai_compatible_ocr.api_url': 'Адрес API',
  'openai_compatible_ocr.api_url.help': 'Базовый адрес из документации сервера, например http://localhost:1234/v1.',
  'openai_compatible_ocr.model': 'Модель',
  'openai_compatible_ocr.model.help': 'Модель, которая видит картинки, например qwen2.5-vl-7b-instruct.',
  'openai_compatible_ocr.api_key': 'Ключ API',
  'openai_compatible_ocr.api_key.help': 'Для локальных серверов обычно не нужен. В режиме отдельного адреса используется первый ключ исходного подключения.',
  'openai_compatible_ocr.resend_missing': 'Досылать недостающее',
  'openai_compatible_ocr.resend_missing.help':
      'Если в ответе нет текста части пузырей — один раз спросить только про них.',
  'openai_compatible_ocr.max_tokens': 'Наибольшая длина ответа (токены)',
  'openai_compatible_ocr.max_tokens.help': 'Хватает на текст нескольких страниц.',
  'openai_compatible_ocr.timeout': 'Время ожидания (секунды)',
  'openai_compatible_ocr.timeout.help': 'Сколько ждать ответа на один запрос.',
  'openai_compatible_ocr.together': 'Распознавать и переводить одним запросом',
  'openai_compatible_ocr.together.help': 'Модель, которая читает, сразу и переводит: один запрос вместо двух, и она видит картинки, пока переводит. Выключено — только читает, переводит выбранный переводчик.',
  'openai_compatible_ocr.only_translation': 'Только перевод, без оригинала',
  'openai_compatible_ocr.only_translation.help':
      'Вместе с «одним запросом»: модель пишет только перевод, без распознанного текста — ответ короче, '
      'токенов меньше. Оригинал пузыря тогда пустой (⋯): по нему не работают словарь и поиск.',
  'openai_compatible_ocr.page_pictures': 'Отправлять и всю страницу',
  'openai_compatible_ocr.page_pictures.help':
      'При «одним запросом»: картинка всей страницы показывает, что происходит и кто говорит (дороже).',
  'openai_compatible_ocr.max_blocks': 'Пузырей в одном запросе',
  'openai_compatible_ocr.max_blocks.help':
      'Страницы идут вместе, пока не наберётся столько пузырей; страница, где их больше, уходит частями.',
  'openai_compatible_ocr.max_pictures': 'Картинок в одном запросе',
  'openai_compatible_ocr.max_pictures.help':
      'Листы с пузырями (и целые страницы); если больше — часть уходит другим запросом.',
  'chat_ocr': 'Вручную через чат (ChatGPT, Gemini, Claude…)',
  'chat_ocr.desc':
      'Вы сами отправляете картинки с пузырями в чат и вставляете его ответ: «Перевести всё» и «Распознать» '
      'откроют окно обмена. Программа ничего не отправляет. Настройки — в разделе «Обмен с чатом».',
  'chat_translator': 'Вручную через чат (ChatGPT, Gemini, Claude…)',
  'chat_translator.desc':
      'Вы сами отправляете текст (и, по желанию, картинки страниц) в чат и вставляете его ответ: «Перевести всё» '
      'и «Перевести» откроют окно обмена. Программа ничего не отправляет. Настройки — в разделе «Обмен с чатом».',
  'aot': 'AOT-GAN',
  'aot.desc': 'Убирает текст и дорисовывает фон; быстро, работает на компьютере.',
  'lama': 'LaMa (манга)',
  'lama.desc':
      'Убирает текст моделью побольше: лучше на сложном фоне, медленнее, скачивание 197 МБ. Работает на компьютере.',
  'text_prep_off': 'Без увеличения',
  'text_prep_off.desc': 'Мелкий текст распознаётся как есть.',
  'plain_x1_5': 'Обычное ×1,5 (без нейросети)',
  'plain_x1_5.desc': 'Мгновенно. Лучше всего для сайтов и игр: у них буквы и так чёткие.',
  'plain_x2': 'Обычное ×2 (без нейросети)',
  'plain_x2.desc': 'Мгновенно. Для комиксов на медленном компьютере.',
  'waifu2x_cunet': 'Нейросеть «Простой»: waifu2x CUNet',
  'waifu2x_cunet.desc': 'Быстрая нейросеть, 5 МБ: около 1 с на страницу-скриншот. Работает на компьютере.',
  'waifu2x_swin': 'Нейросеть «Средний»: waifu2x Swin-UNet',
  'waifu2x_swin.desc': 'Лучшая на скриншотах манги, 17 МБ: около 2 с на страницу-скриншот. Работает на компьютере.',
  'fatality_comix': 'Нейросеть «Высокий»: Fatality Comix',
  'fatality_comix.desc':
      'Убирает типографский растр, лучшая в проверке (по умолчанию для комиксов); около 15 с на страницу-скриншот, 64 МБ. Работает на '
      'компьютере. Автор Twittman, лицензия CC-BY-NC-SA 4.0 (только некоммерческое использование).',
  'mock': 'Тестовый переводчик (без сети)',
  'mock.desc': 'Ничего не переводит: помечает текст языком перевода. Для проверки работы без сети.',
  'mock.style': 'Вывод',
  'opus_mt': 'Офлайн',
  'opus_mt.desc':
      'Переводит прямо на компьютере: без интернета и ключей. Низкое — OPUS-MT (английский и русский, около 0,5 с '
      'на пузырь); Среднее, Высокое, Ультра — нейросети Index-Translate (естественнее, слушаются глоссария и '
      'подсказок; несколько секунд на пузырь и больше памяти).',
  'web_chat_ocr': 'Чат-сайт в браузере',
  'web_chat_ocr.desc':
      'Пузыри читает (и переводит) чат-ИИ сайта: туда уходят картинки пузырей. Без ключа — как будто вы спросили сами. '
      'Сайты не любят автоматизацию: сайт может попросить пройти проверку, а его правила могут это запрещать.',
  'web_chat_ocr.recipe': 'Сайт',
  'web_chat_ocr.recipe.help': 'Какой чат-сайт отвечает. Ключ не нужен: сайт используется как в браузере.',
  'web_chat_ocr.recipe.google_ai_mode': 'Google: Режим ИИ',
  'web_chat_ocr.recipe.deepseek': 'DeepSeek (вход — в его окне)',
  'web_chat_ocr.browser': 'Браузер',
  'web_chat_ocr.browser.help': 'Где открывается сайт.',
  'web_chat_ocr.browser.window': 'Окно браузера программы',
  'web_chat_ocr.browser.own': 'Мой Chrome или Edge (расширение)',
  'web_chat_ocr.profile': 'Профиль',
  'web_chat_ocr.profile.help': 'Для окна программы: вход и cookies одного профиля не попадают в другой.',
  'web_chat_ocr.profile.main': 'Мой (вход сохраняется)',
  'web_chat_ocr.profile.clean': 'Чистый (сбрасывается одной кнопкой)',
  'web_chat_ocr.hide_window': 'Прятать окно, пока всё работает',
  'web_chat_ocr.hide_window.help': 'Окно покажется само, если сайт чего-то попросит (проверку, вход).',
  'web_chat_ocr.keep_page': 'Продолжать в открытом чате',
  'web_chat_ocr.keep_page.help':
      'Вопросы уходят в чат, открытый в окне браузера, следующими сообщениями: откройте чат, настройте его '
      '(например, задайте начальный промпт), спрячьте окно. Стартовая страница открывается, только если в окне другой сайт.',
  'web_chat_ocr.recipe_file': 'Свой файл рецепта',
  'web_chat_ocr.recipe_file.help': 'Файл рецепта (.ctsrecipe.json) вместо сайта выше.',
  'web_chat_ocr.timeout': 'Время ожидания (секунды)',
  'web_chat_ocr.timeout.help': 'Сколько ждать одного ответа (время на ваши проверки не считается).',
  'web_chat_ocr.resend_missing': 'Досылать недостающее',
  'web_chat_ocr.resend_missing.help': 'Если в ответе нет части пузырей — один раз спросить только про них.',
  'web_chat_ocr.together': 'Распознавать и переводить одним запросом',
  'web_chat_ocr.together.help':
      'Чат, который читает, сразу и переводит: одно сообщение вместо двух, и он видит картинки, пока переводит.',
  'web_chat_ocr.only_translation': 'Только перевод, без оригинала',
  'web_chat_ocr.only_translation.help':
      'При «одном запросе»: чат пишет только перевод, без прочитанного текста (ответ короче).',
  'web_chat_ocr.page_pictures': 'Отправлять и всю страницу',
  'web_chat_ocr.page_pictures.help':
      'При «одном запросе»: картинка всей страницы показывает, что происходит и кто говорит.',
  'web_chat_ocr.max_blocks': 'Пузырей в одном сообщении',
  'web_chat_ocr.max_blocks.help':
      'Страницы идут вместе, пока пузырей не больше этого; страница с большим числом уходит частями.',
  'web_chat_ocr.max_pictures': 'Картинок в одном сообщении',
  'web_chat_ocr.max_pictures.help':
      'Многие чат-сайты принимают одну картинку в сообщении; остальные уходят другими сообщениями.',
  'web_chat': 'Чат-сайт в браузере',
  'web_chat.desc':
      'Текст, прочитанный на компьютере, переводит чат-ИИ сайта. Без ключа — как будто вы спросили сами. '
      'Сайты не любят автоматизацию: сайт может попросить пройти проверку, а его правила могут это запрещать.',
  'web_chat.recipe': 'Сайт',
  'web_chat.recipe.help': 'Какой чат-сайт отвечает. Ключ не нужен: сайт используется как в браузере.',
  'web_chat.recipe.google_ai_mode': 'Google: Режим ИИ',
  'web_chat.recipe.deepseek': 'DeepSeek (вход — в его окне)',
  'web_chat.browser': 'Браузер',
  'web_chat.browser.help': 'Где открывается сайт.',
  'web_chat.browser.window': 'Окно браузера программы',
  'web_chat.browser.own': 'Мой Chrome или Edge (расширение)',
  'web_chat.profile': 'Профиль',
  'web_chat.profile.help': 'Для окна программы: вход и cookies одного профиля не попадают в другой.',
  'web_chat.profile.main': 'Мой (вход сохраняется)',
  'web_chat.profile.clean': 'Чистый (сбрасывается одной кнопкой)',
  'web_chat.hide_window': 'Прятать окно, пока всё работает',
  'web_chat.hide_window.help': 'Окно покажется само, если сайт чего-то попросит (проверку, вход).',
  'web_chat.keep_page': 'Продолжать в открытом чате',
  'web_chat.keep_page.help':
      'Вопросы уходят в чат, открытый в окне браузера, следующими сообщениями: откройте чат, настройте его '
      '(например, задайте начальный промпт), спрячьте окно. Стартовая страница открывается, только если в окне другой сайт.',
  'web_chat.recipe_file': 'Свой файл рецепта',
  'web_chat.recipe_file.help': 'Файл рецепта (.ctsrecipe.json) вместо сайта выше.',
  'web_chat.timeout': 'Время ожидания (секунды)',
  'web_chat.timeout.help': 'Сколько ждать одного ответа (время на ваши проверки не считается).',
  'web_chat.pages_per_request': 'Страниц в одном сообщении',
  'web_chat.pages_per_request.help':
      'Больше 1: соседние страницы уходят одним сообщением, и чат помнит имена и сюжет; сообщений меньше.',
  'web_chat.pages_per_request.info':
      'У каждой строки метка вида 02-005 (страница 2, пузырь 5), поэтому чат видит, где кончается страница. '
      'Считаются только страницы с текстом, страницы разных глав вместе не уходят. С «Отправлять картинку '
      'страницы» уходят картинки всех страниц: сайт должен принимать несколько картинок в одном сообщении.',
  'web_chat.resend_missing': 'Досылать недостающее',
  'web_chat.resend_missing.help': 'Если в ответе нет части пузырей — один раз спросить только про них.',
  'opus_mt.level': 'Уровень',
  'opus_mt.level.auto': 'Автоматически (по памяти)',
  'opus_mt.level.low': 'Низкое (OPUS-MT)',
  'opus_mt.level.medium': 'Среднее (Index-Translate-2B)',
  'opus_mt.level.high': 'Высокое (Index-Translate-9B)',
  'opus_mt.level.ultra': 'Ультра (Index-Translate-35B, около 23 ГБ памяти)',
  'opus_mt.level.help': 'Автоматически — самый высокий уровень до «Высокого», который помещается в память этого устройства («Ультра» — только вручную).',
  'opus_mt.level.info':
      'Низкое: OPUS-MT tc-big (370 МБ на направление, около 1,3 ГБ памяти, меньше секунды на пузырь; только '
      'английский и русский). Среднее: Index-Translate-2B (1,3 ГБ, около 2 ГБ памяти, 3–5 с на пузырь на слабом '
      'ноутбуке). Высокое: Index-Translate-9B (4,7 ГБ, около 4,9 ГБ памяти, 12–14 с на пузырь на слабом ноутбуке, 4–5 с на 6-ядерном '
      'процессоре). Ультра: Index-Translate-35B-A3B — лучший перевод (21,7 ГБ, около 23 ГБ памяти, около 3 с на '
      'пузырь на 6-ядерном процессоре). «Автоматически» оставляет 2,7 ГБ программе и остальным шагам (замер '
      'полной обработки страницы). Пока работает только на Windows. '
      'Лицензии: CC-BY 4.0 (Helsinki-NLP), Apache-2.0 (bilibili Index).',
  'opus_mt.quick': 'Быстрее («Низкое»)',
  'opus_mt.quick.help':
      'Низкое: один вариант каждой фразы вместо четырёх — примерно втрое быстрее, чуть менее точно. Экранный '
      'переводчик берёт это значение отсюда («Как в редакторе») или своё («Свои настройки для экрана»).',
  'opus_mt.follow_notes': 'Слушаться глоссария и подсказок',
  'opus_mt.follow_notes.help':
      'Среднее и выше: глоссарий, «кто говорит» и доп. контекст комикса уходят нейросети. Выключите, если '
      'перевод начал повторять подсказки.',
  'openrouter': 'OpenRouter',
  'openrouter.desc':
      'Перевод большой языковой моделью через OpenRouter (openrouter.ai): один ключ на сотни моделей '
      'разных компаний, часть из них бесплатные.',
  'openrouter.model': 'Модель',
  'openrouter.model.help': 'Выберите из списка («Выбрать…») или впишите её id.',
  'openrouter.api_key': 'Ключ API',
  'openrouter.api_key.help': 'Делается на openrouter.ai: «Получить ключ».',
  'openrouter.pages_per_request': 'Страниц в одном запросе',
  'openrouter.pages_per_request.help':
      'Больше 1 — соседние страницы уходят вместе: модель лучше держит имена и сюжет, запросов меньше.',
  'openrouter.pages_per_request.info': _pagesInfo,
  'openrouter.resend_missing': 'Досылать недостающее',
  'openrouter.resend_missing.help': 'Если в ответе нет перевода части пузырей — один раз спросить только про них.',
  'openrouter.resend_missing.info': _resendInfo,
  'openrouter.temperature': 'Температура',
  'openrouter.temperature.info':
      'Насколько свободно модель подбирает слова. Ниже — точнее и одинаковее, выше — разнообразнее, '
      'но больше ошибок. Для перевода обычно от 0 до 1.',
  'openrouter.max_tokens': 'Наибольшая длина ответа (токены)',
  'openrouter.max_tokens.info':
      'Самый длинный ответ, который может дать модель. Если перевод страницы обрывается, увеличьте. '
      'Токен — примерно 3–4 буквы. Пока здесь 5000, для нескольких страниц в одном запросе программа просит до 16000.',
  'openrouter.timeout': 'Время ожидания (секунды)',
  'openrouter.timeout.info': 'Сколько ждать ответа сервера. Медленные бесплатные модели могут отвечать долго.',
  'openai_compatible': 'Свой сервер (OpenAI-совместимый)',
  'openai_compatible.desc':
      'Перевод большой языковой моделью через любой OpenAI-совместимый сервер, адрес которого вы укажете: '
      'локальный LM Studio / Ollama / llama.cpp, OpenAI, DeepSeek и другие. Для OpenRouter есть свой переводчик.',
  'openai_compatible.api_url': 'Адрес API',
  'openai_compatible.api_url.help':
      'Базовый адрес из документации сервера, например http://localhost:11434/v1 для Ollama.',
  'openai_compatible.model': 'Модель',
  'openai_compatible.model.help':
      'Укажите идентификатор модели или оставьте поле пустым для модели по умолчанию на сервере.',
  'openai_compatible.api_key': 'Ключ API',
  'openai_compatible.api_key.help': 'Для большинства локальных серверов не нужен.',
  'openai_compatible.pages_per_request': 'Страниц в одном запросе',
  'openai_compatible.pages_per_request.help':
      'Больше 1 — соседние страницы уходят вместе: модель лучше держит имена и сюжет, запросов меньше.',
  'openai_compatible.pages_per_request.info': _pagesInfo,
  'openai_compatible.resend_missing': 'Досылать недостающее',
  'openai_compatible.resend_missing.help':
      'Если в ответе нет перевода части пузырей — один раз спросить только про них.',
  'openai_compatible.resend_missing.info': _resendInfo,
  'openai_compatible.temperature': 'Температура',
  'openai_compatible.temperature.info':
      'Насколько свободно модель подбирает слова. Ниже — точнее и одинаковее, выше — разнообразнее, '
      'но больше ошибок. Для перевода обычно от 0 до 1.',
  'openai_compatible.max_tokens': 'Наибольшая длина ответа (токены)',
  'openai_compatible.max_tokens.info':
      'Самый длинный ответ, который может дать модель. Если перевод страницы обрывается, увеличьте. '
      'Токен — примерно 3–4 буквы. Пока здесь 5000, для нескольких страниц в одном запросе программа просит до 16000.',
  'openai_compatible.token_limit_param': 'Параметр ограничения длины',
  'openai_compatible.token_limit_param.help':
      'Как сервер называет ограничение длины: max_tokens для старых серверов, '
      'none — не передавать.',
  'openai_compatible.token_limit_param.info':
      'Вместе с запросом программа говорит серверу, какой самый длинный ответ ей нужен '
      '(«Наибольшая длина ответа» выше). Разные серверы ждут это под разными названиями. '
      'max_completion_tokens — новое название (OpenRouter, OpenAI), max_tokens — старое (многие локальные '
      'серверы и старые модели), none — не передавать вовсе. Менять, только если сервер отвечает ошибкой '
      'про этот параметр.',
  'openai_compatible.timeout': 'Время ожидания (секунды)',
  'openai_compatible.timeout.info':
      'Сколько ждать ответа сервера. Медленные бесплатные модели и локальные серверы на слабом компьютере '
      'могут отвечать долго.',
};

const _sharedRequestFieldsRu = {
  'chat_path': 'Путь чата',
  'chat_path.help': 'Добавляется к адресу API. Пустое поле означает chat/completions.',
  'models_path': 'Путь списка моделей',
  'models_path.help': 'Добавляется к адресу API. Пустое поле означает models.',
  'request_options': 'Дополнительные поля запроса (JSON)',
  'request_options.help': 'Объект JSON, например {"top_p": 0.9}. Значение null убирает поле. Поля model, messages и stream формирует программа.',
};

String? _lookup(BuildContext context, String key) =>
    Localizations.localeOf(context).languageCode == 'ru' ? _ru[key] : null;

String? _requestField(BuildContext context, String key) =>
    Localizations.localeOf(context).languageCode == 'ru' ? _sharedRequestFieldsRu[key] : null;

String pluginName(BuildContext context, PluginInfo info) => _lookup(context, info.id) ?? info.displayName;

String pluginDescription(BuildContext context, PluginInfo info) =>
    _lookup(context, '${info.id}.desc') ?? info.description;

String fieldLabel(BuildContext context, PluginInfo info, SettingField field) =>
    _lookup(context, '${info.id}.${field.key}') ?? _requestField(context, field.key) ?? field.label;

String fieldHelp(BuildContext context, PluginInfo info, SettingField field) =>
    _lookup(context, '${info.id}.${field.key}.help') ?? _requestField(context, '${field.key}.help') ?? field.help;

String fieldInfo(BuildContext context, PluginInfo info, SettingField field) =>
    _lookup(context, '${info.id}.${field.key}.info') ?? field.info;

String optionLabel(BuildContext context, PluginInfo info, SettingField field, String value, String label) =>
    _lookup(context, '${info.id}.${field.key}.$value') ?? label;
