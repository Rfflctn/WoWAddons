# Changelog

История изменений аддона. Формат основан на Keep a Changelog.

## [0.1.0] - 2026-11-15

### Added

- Первая версия аддона под WoW Forever 1.60.1 (interface `16001`): значение
  «Доход» из Auctionator показывается справа в каждой строке списка рецептов
  окна профессии (`hooksecurefunc` на `ProfessionsRecipeListRecipeMixin:Init`).
- Расчёт — только средствами Auctionator: `CalculateCraftCost` +
  `CreateProfessionsRecipeTransaction`, цена результата из его API
  (`GetAuctionPriceByItemLink`/`ByItemID`), прибыль по его константам
  (`AfterAHCut`, округление вне Forever). Своей экономики нет.
- Правила вывода: отрицательные и нулевые значения скрыты; нет цены на
  крафт-предмет — строки нет; часть цен отсутствует — префикс `~`.
- Деньги в строке — значками (`Interface\MoneyFrame\UI-GoldIcon` и т.д.), а не
  буквами; показываются максимум две старшие единицы (золото+серебро,
  серебро+медь или только медь).
- `/pp debug` разбирает выбранный рецепт: предмет-результат и его аукционная цена,
  себестоимость, доход Auctionator и причина, почему строка пустая (нет цены
  результата / доход <= 0 / нет данных Blizzard).
- Обновление значений после скана Auctionator (`RegisterForDBUpdate`, троттлинг
  1 с) и при открытии окна профессии; кэш по `recipeID` с инвалидацией по версии
  базы цен.
- Команды `/pp` (`status|on|off|debug|help`) и `/craftprofit`; сохранение
  переключателя в `ProfessionsProfitDB` (`DB_SCHEMA = 1`).
- Локали `enUS`/`ruRU`.
