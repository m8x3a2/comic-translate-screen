# Milestones / Вехи

The history of the port (stage 1), moved here from the README.
История переноса (этап 1), перенесена сюда из README.

## English

| Milestone | Scope | State |
|---|---|---|
| M0 | Project skeleton, `cts` CLI, diagnostics | done |
| M1 | Core model, plugin registry, settings and secrets, model manager, ONNX Runtime, OpenCV | done |
| M2 | Text and bubble detection (RT-DETR-v2), line splitting, `cts detect`; identical output to the original on the test pages | done |
| M3 | OCR: PaddleOCR and manga-ocr (identical output to the original), Windows OCR, `cts ocr` | done |
| M4 | Translation: the original's LLM protocol, an OpenAI-compatible provider (OpenRouter, OpenAI, local servers), an offline test translator, `cts translate` | done |
| M5 | Text removal: mask, fast fill of uniform bubbles, AOT and LaMa inpainting (identical output to the original), `cts mask`, `cts inpaint` | done |
| M6 | Text rendering; the whole pipeline in one command (`cts process`); golden checks and benchmarks | done |
| M7 | The window: open images, folders, comic archives and PDF; page list and viewer; "Translate all" in the background with progress, stop and report; settings; models folder and offline model import; enlarging small pages so the translation stays sharp | done |
| M8 | Manual mode: single steps on a page (find text, recognize, translate, mask, clean); boxes, brush and eraser; moving, resizing and turning the translation; per-bubble font, size, colours and outline; undo/redo; find and replace; keyboard shortcuts | done |
| M8.1 | Full screen (F11); API keys: show what you typed, the last 4 characters of a saved key, replace and delete; OpenRouter key balance on request; a per-model usage counter kept on this computer | done |
| M9 | Projects `.ctsproj` (save, open, recent, autosave, crash recovery); export to a folder, ZIP, CBZ, CB7, PDF: translations, cleaned pages, texts, by chapter; added fonts; languages per page; steps on several pages; all-boxes tools; embedded PDF pictures | done |
| M9.1 | Settings reset (one section or all); a solid text outline at any width; Space / Ctrl + left button moves the page; models grouped (main, by language, extra) with "download what is needed", "download all", "check all"; an "i" explaining models and settings | done |
| M10 | Webtoon mode: all pages as one strip (wheel scrolls, Ctrl + wheel zooms, light on long chapters); a bubble cut by the edge between two pages is read, cleaned and drawn whole; very tall pictures shown in tiles; export of the strip as one picture or cut again into parts along even rows | done |
| M11 | PSD files for Photoshop: each page with the original, the cleaned places and the translation as editable text layers (font, size, colours, outline, rotation); opening PSD files of this program, of the original Comic Translate and of other programs; `cts psd info` | done |
| M12 | Polish | planned |

## Differences from the original (stage 1)

- OCR runs locally, as in the original's default: PaddleOCR (PP-OCRv5/v6, ONNX)
  and manga-ocr for Japanese. New: the OCR built into Windows (Windows.Media.Ocr;
  ML Kit on Android later) as a light alternative that needs no model download.
  Paid cloud OCR is removed.
- Translation: an offline test translator, OpenRouter (its own translator: pick a model from the list, key details) and any other OpenAI-compatible server ("Own server")
  (works with OpenRouter, OpenAI, DeepSeek, LM Studio, Ollama, llama.cpp server)
  with the original's prompt. Other providers will return one by one. A server
  on `localhost` counts as local; anything else is marked and needs approval.
- New: small pages (screenshots, low-resolution scans) are enlarged before the
  translation is drawn, so the letters stay sharp when the result is viewed or
  printed larger (setting "Enlarging": automatic by default, ×2/×3/×4 or to a
  width; the neural upscalers are planned for stage 2).
- Models can live in any folder and can be installed from files copied from
  another computer (no internet needed).
- Projects save themselves by default (the original's autosave is off by
  default); the undo history is not kept in a project. A PDF page gives its
  embedded picture only when it is one picture with nothing visible drawn over
  it (the original takes the first picture of any page and could lose text);
  other pages are rendered at 200 dpi (the original: 72).
- New: for OpenRouter, a button shows what is left of the key's limit, and the program
  keeps its own per-model usage counter (requests, tokens, cost, today and in total),
  stored only on this computer and never sent anywhere.
- Removed: sign-in, accounts, credits, paid cloud OCR, automatic update checks.

## Русский

| Веха | Содержание | Состояние |
|---|---|---|
| M0 | Каркас проекта, CLI `cts`, диагностика | готово |
| M1 | Модель данных, реестр плагинов, настройки и секреты, менеджер моделей, ONNX Runtime, OpenCV | готово |
| M2 | Поиск текста и пузырей (RT-DETR-v2), разбиение на строки, `cts detect`; результат совпадает с оригиналом на тестовых страницах | готово |
| M3 | OCR: PaddleOCR и manga-ocr (результат совпадает с оригиналом), системный OCR Windows, `cts ocr` | готово |
| M4 | Перевод: протокол LLM из оригинала, OpenAI-совместимый провайдер (OpenRouter, OpenAI, локальные серверы), офлайн-заглушка, `cts translate` | готово |
| M5 | Очистка текста: маска, быстрая заливка однотонных пузырей, нейросети AOT и LaMa (результат совпадает с оригиналом), `cts mask`, `cts inpaint` | готово |
| M6 | Отрисовка текста; весь конвейер одной командой (`cts process`); проверка по эталонам и замер скорости | готово |
| M7 | Окно программы: открытие картинок, папок, архивов комиксов и PDF; список страниц и просмотр; «Перевести всё» в фоне с прогрессом, остановкой и отчётом; настройки; папка моделей и импорт моделей без интернета; увеличение маленьких страниц, чтобы перевод был чётким | готово |
| M8 | Ручной режим: отдельные шаги на странице (найти текст, распознать, перевести, маска, очистить); рамки, кисть и ластик; перемещение, размер и поворот перевода; шрифт, размер, цвета и обводка для каждого пузыря; отмена и повтор; поиск и замена; горячие клавиши | готово |
| M8.1 | Полноэкранный режим (F11); ключи API: показать введённое, последние 4 символа сохранённого, замена и удаление; остаток ключа OpenRouter по кнопке; счётчик расхода по моделям на этом компьютере | готово |
| M9 | Проекты `.ctsproj` (сохранение, открытие, недавние, автосохранение, восстановление после сбоя); экспорт в папку, ZIP, CBZ, CB7, PDF — переводы, очищенные страницы, тексты, по главам; импорт шрифтов; языки у каждой страницы; шаги для нескольких страниц; кнопки для всех рамок; встроенные картинки PDF | готово |
| M9.1 | Сброс настроек (раздела или всех); сплошная обводка текста при любой толщине; пробел / Ctrl + левая кнопка двигают страницу; модели по группам (основные, по языкам, дополнительно) с кнопками «Скачать нужные», «Скачать все», «Проверить все»; значок «i» с пояснениями у моделей и настроек | готово |
| M10 | Режим вебтуна: все страницы одной лентой (колесо — прокрутка, Ctrl + колесо — масштаб, длинные главы не тормозят); пузырь, разрезанный краем между страницами, распознаётся, очищается и рисуется целиком; очень длинные картинки показываются по частям; экспорт ленты одной картинкой или нарезкой заново по ровным строкам | готово |
| M11 | Файлы PSD для Photoshop: каждая страница — оригинал, очищенные места и перевод редактируемыми текстовыми слоями (шрифт, размер, цвета, обводка, поворот); открытие PSD этой программы, оригинального Comic Translate и других программ; `cts psd info` | готово |
| M12 | Полировка | в планах |

## Отличия от оригинала (этап 1)

- OCR локальный, как вариант «по умолчанию» в оригинале: PaddleOCR (PP-OCRv5/v6, ONNX) и
  manga-ocr для японского. Новое: системный OCR Windows (на Android позже ML Kit) как лёгкая
  альтернатива без скачивания моделей.
- Перевод: офлайн-заглушка для тестов, OpenRouter (свой переводчик: выбор модели из списка, сведения о ключе) и любой другой OpenAI-совместимый сервер («Свой сервер»)
  (OpenRouter, OpenAI, DeepSeek, LM Studio, Ollama, сервер llama.cpp) с промптом оригинала.
  Остальные вернутся по одному. Сервер на `localhost` считается локальным, всё остальное
  помечается и требует разрешения.
- Новое: маленькие страницы (скриншоты, сканы низкого разрешения) увеличиваются перед
  наложением перевода, поэтому буквы остаются чёткими при просмотре и печати (настройка
  «Увеличение»: по умолчанию автоматически, можно ×2/×3/×4 или до заданной ширины;
  варианты с нейросетью — на этапе 2).
- Модели можно хранить в любой папке и ставить из файлов, скопированных с другого
  компьютера (интернет не нужен).
- Проекты: автосохранение включено по умолчанию (в оригинале выключено); история отмены в
  проекте не хранится. Из PDF встроенная картинка берётся, только если страница — это одна
  картинка без видимого текста поверх (оригинал берёт первую картинку любой страницы и мог
  потерять текст); остальные страницы рисуются в 200 dpi (в оригинале — 72).
- Новое: у OpenRouter можно по кнопке узнать остаток ключа, а программа сама ведёт счётчик
  расхода по моделям (запросы, токены, стоимость — сегодня и всего). Счётчик хранится только
  на этом компьютере и никуда не отправляется.
- PSD пишется и читается своим кодом (в оригинале — библиотека PhotoshopAPI) с теми же именами
  слоёв, поэтому файлы подходят обеим программам. Новое: в файле есть готовая склеенная картинка
  (её видят просмотрщики и Krita), у каждого текстового слоя — текст, как его нарисовала программа,
  а данные страницы хранятся внутри файла, так что PSD открывается обратно с распознанным текстом.
  Вертикальный текст сохраняется картинкой, а не текстовым слоем.
- Убраны вход, аккаунты, кредиты, платные облачные OCR и автоматическая проверка обновлений.
