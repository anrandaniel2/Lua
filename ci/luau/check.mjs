import { readFile } from 'node:fs/promises';
import { fileURLToPath } from 'node:url';
import { Lua } from '@luau-rs/luau';

const scriptPath = fileURLToPath(new URL('../../Mm2.luau.txt', import.meta.url));
const source = await readFile(scriptPath, 'utf8');
const lua = await Lua.create({ sandbox: true });

const tabMethods = new Set([
  'CreateButton',
  'CreateToggle',
  'CreateSwitch',
  'CreateSection',
  'CreateText',
  'CreateDivider',
  'CreateProgress',
  'CreateConsole',
  'CreateStat',
  'CreateSlider',
  'CreateDropdown',
  'CreateInput',
  'CreateKeybind',
  'CreateColorPicker',
  'CreateGroup',
  'Select',
]);
const tabMethodCalls = [...source.matchAll(/\b(?:Tabs|tbl2)\.[A-Za-z_]\w*:(\w+)\s*\(/g)];
const unsupportedCalls = tabMethodCalls
  .map(([, method]) => method)
  .filter((method) => !tabMethods.has(method));
if (tabMethodCalls.length === 0 || unsupportedCalls.length > 0) {
  throw new Error(`Invalid Rayfield Gen 2 Tab methods: ${[...new Set(unsupportedCalls)].join(', ') || 'no tab calls found'}`);
}
if (!/sidebarLayout\s*=\s*true/.test(source)) {
  throw new Error('Rayfield window must enable sidebarLayout so tabs render in the Gen 2 sidebar.');
}

const tabDeclarations = [...source.matchAll(/Window:CreateTab\(\s*\{([^}]+)\}\s*\)/g)];
const visibleTabs = tabDeclarations.filter(([, properties]) => !/neglectSelector\s*=\s*true/.test(properties));
if (visibleTabs.length !== 11 || visibleTabs.some(([, properties]) => !/\bicon\s*=/.test(properties))) {
  throw new Error('Every visible script tab must use a Gen 2 icon, and no extra Settings tab may be created.');
}
const builtInIconIds = new Set([
  '83277910885129', '108115485663409', '88738500661569', '129180860773723',
  '100604009889706', '88479147175134', '125626312718314', '91452555903853',
  '111263549366178', '125823673784681', '80387863064905',
]);
const tabIconBlock = source.match(/local tabIcons = \{([\s\S]*?)\n\s*\}/);
const tabIconIds = tabIconBlock ? [...tabIconBlock[1].matchAll(/=\s*(\d+)/g)].map(([, id]) => id) : [];
if (tabIconIds.length !== 11 || tabIconIds.some((id) => !builtInIconIds.has(id))) {
  throw new Error('Visible tabs must use Rayfield Gen 2 cached icon IDs.');
}
const componentIconLines = source.split('\n').filter((line) => /^\s*icon\s*=/.test(line) && !line.includes('rbxassetid://'));
const unsupportedIconIds = componentIconLines.flatMap((line) => line.match(/\b\d{10,}\b/g) ?? [])
  .filter((id) => !builtInIconIds.has(id));
if (unsupportedIconIds.length > 0) {
  throw new Error(`Unsupported Rayfield icon IDs: ${[...new Set(unsupportedIconIds)].join(', ')}`);
}
if (/Window:CreateTab\(\s*\{[^}]*name\s*=\s*["']Settings["']/.test(source)) {
  throw new Error('Use Rayfield\'s built-in Settings tab instead of creating another Settings tab.');
}
if (!/local settingsTab\s*=\s*Window\.rfSettings/.test(source)
  || !/settingsTab\.forgetState\s*=\s*false/.test(source)
  || !/Settings\s*=\s*settingsTab/.test(source)) {
  throw new Error('Script Settings controls must be attached to Rayfield\'s built-in Settings tab.');
}

const firstBootBlock = source.indexOf('\ndo\n');
const themeDeclaration = source.indexOf('local themeNames = { "Default", "Rose", "Amethyst", "Cobalt", "Ember", "Frost" }');
const selectedThemeDeclaration = source.indexOf('local selectedTheme = "Rose"');
const backgroundHelperDeclaration = source.indexOf('local applyWindowBackground');
const themeDropdownStart = source.indexOf('name = "Select Theme"');
const applyThemeButtonStart = source.indexOf('name = "Apply Theme"', themeDropdownStart);
const themeDropdown = source.slice(themeDropdownStart, applyThemeButtonStart);
if (firstBootBlock < 0 || themeDeclaration < 0 || themeDeclaration > firstBootBlock
  || selectedThemeDeclaration < 0 || selectedThemeDeclaration > firstBootBlock
  || backgroundHelperDeclaration < 0 || backgroundHelperDeclaration > firstBootBlock
  || themeDropdownStart < 0 || applyThemeButtonStart < 0
  || !/options\s*=\s*themeNames/.test(themeDropdown)
  || !/value\s*=\s*selectedTheme/.test(themeDropdown)
  || !/table\.find\(themeNames, themeName\)/.test(themeDropdown)
  || !/Window:ChangeTheme\(selectedTheme\)/.test(themeDropdown)
  || !/Tabs\.Settings:CreateSection\(\{\s*name = "Theme and Background"/.test(source)
  || !/Tabs\.Settings:CreateDropdown\(\{\s*name = "Select Theme"/.test(source)
  || !/Tabs\.Misc:CreateButton\(\{[\s\S]*?name = "Theme and Background Settings"[\s\S]*?Window\.rfSettings:Select\(\)/.test(source)
  || /pairs\(themeNames\)|MM2Theme|Window:ChangeTheme\(MM2Theme\)|Window:SetBackgroundImage/.test(source)) {
  throw new Error('Theme/background state must use built-in theme names and apply selections through Gen 2.');
}
if (/\bicon\s*=\s*"(?!rbxasset(?:id|):|rbxthumb:)[^"]+"/.test(source)) {
  throw new Error('Rayfield Gen 2 image icons must use an asset ID, not an unsupported Lucide name string.');
}
const backgroundHelperImplementation = source.indexOf('applyWindowBackground = function(imageId)');
const backgroundHelperEnd = source.indexOf('Window:CreateTag', backgroundHelperImplementation);
const backgroundHelper = source.slice(backgroundHelperImplementation, backgroundHelperEnd);
const backgroundDropdownStart = source.indexOf('name = "Select Background"');
const customBackgroundStart = source.indexOf('name = "Background ID / URL"');
const miscSettingsButtonStart = source.indexOf('name = "Theme and Background Settings"');
const keybindSectionStart = source.indexOf('name = "Keybind"', customBackgroundStart);
const backgroundDropdown = source.slice(backgroundDropdownStart, customBackgroundStart);
const customBackground = source.slice(customBackgroundStart, keybindSectionStart);
const themeSettingsBuildCall = source.indexOf('buildThemeBackgroundSettings()');
const tabsInitialization = source.indexOf('Tabs = fn20()');
if (backgroundHelperImplementation < 0 || backgroundHelperEnd < 0
  || !backgroundHelper.includes('Instance.new("ImageLabel")')
  || !backgroundHelper.includes('windowBackgroundImage.Image = imageId')
  || !backgroundHelper.includes('backgroundImage.ZIndex = tonumber(Window.main.ZIndex) or 1')
  || backgroundDropdownStart < 0 || customBackgroundStart < 0 || miscSettingsButtonStart < 0 || keybindSectionStart < 0
  || !backgroundDropdown.includes('background = backgrounds[name] or ""')
  || !backgroundDropdown.includes('applyWindowBackground(background)')
  || !customBackground.includes('normalizeBackground(tostring(input or ""))')
  || !customBackground.includes('applyWindowBackground(background)')
  || tabsInitialization < 0 || themeSettingsBuildCall < tabsInitialization
  || !source.includes('Window.rfSettings:Select()')
  || !source.includes('["No Background"] = ""')) {
  throw new Error('Theme/background pickers must be built in Settings and reachable from the visible shortcut.');
}
if (/\bdescription\s*=\s*"[^"]*[&<>][^"]*"/i.test(source)) {
  throw new Error('Descriptions must be plain, RichText-safe copy (avoid raw ampersands or angle brackets).');
}
if (source.includes('Ã—') || !source.includes('autoShootState.inputBusy')
  || !source.includes('autoShootState.inputGeneration')
  || !source.includes('Hub.TouchButtons.ToggleAutoShootButton(arg)')
  || !source.includes('Hub.UpdateAutoShoot')
  || !/task\.wait\(math\.min\(retryInterval, remaining\)\)/.test(source)) {
  throw new Error('Known UI text corruption or Auto Shoot input wiring regression detected.');
}

try {
  const bytecode = lua.compile(source);
  if (bytecode.byteLength === 0) {
    throw new Error('the compiler returned empty bytecode');
  }
  console.log(`Rayfield Gen 2 Tab API check passed (${tabMethodCalls.length} calls).`);
  console.log(`Luau syntax check passed (${source.length} source bytes, ${bytecode.byteLength} bytecode bytes).`);
} catch (error) {
  console.error(`Luau syntax check failed: ${error?.message ?? error}`);
  process.exitCode = 1;
}
