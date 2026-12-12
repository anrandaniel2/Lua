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
const expectedTabIcons = {
  Discord: '97532166733358',
  Compatibility: '87354736164608',
  Visuals: '100033680381365',
  Crosshair: '134242818164054',
  Combat: '81872698913435',
  Misc: '112148279212860',
  Player: '136485052187963',
  Farm: '116510979641930',
  Anims: '125020872044147',
  Radio: '85611589536956',
  Teleports: '84279202219901',
};
const tabIconEntries = tabIconBlock
  ? [...tabIconBlock[1].matchAll(/^\s*(\w+)\s*=\s*(\d+)/gm)]
  : [];
const tabIconMap = Object.fromEntries(tabIconEntries.map(([, name, id]) => [name, id]));
const tabIconSetupStart = source.indexOf('local function setTabIcon(tab, iconId)');
const tabIconSetupEnd = source.indexOf('local settingsTab = Window.rfSettings', tabIconSetupStart);
const tabIconSetup = source.slice(tabIconSetupStart, tabIconSetupEnd);
const expectedTabIconTargets = [
  '{ discordTab, tabIcons.Discord }',
  '{ compatTab, tabIcons.Compatibility }',
  '{ visualsTab, tabIcons.Visuals }',
  '{ crosshairTab, tabIcons.Crosshair }',
  '{ combatTab, tabIcons.Combat }',
  '{ miscTab, tabIcons.Misc }',
  '{ movementTab, tabIcons.Player }',
  '{ farmTab, tabIcons.Farm }',
  '{ animsTab, tabIcons.Anims }',
  '{ radioTab, tabIcons.Radio }',
  '{ teleportsTab, tabIcons.Teleports }',
];
if (tabIconEntries.length !== Object.keys(expectedTabIcons).length
  || Object.entries(expectedTabIcons).some(([name, id]) => tabIconMap[name] !== id)
  || visibleTabs.some(([, properties]) => !/icon\s*=\s*""/.test(properties))
  || tabIconSetupStart < 0 || tabIconSetupEnd < 0
  || !tabIconSetup.includes('tab.topbarItemIcon')
  || !tabIconSetup.includes('iconLabel.Image = "rbxassetid://" .. tostring(iconId)')
  || !tabIconSetup.includes('iconLabel.ImageRectSize = Vector2.zero')
  || !tabIconSetup.includes('iconLabel.ImageRectOffset = Vector2.zero')
  || expectedTabIconTargets.some((target) => !tabIconSetup.includes(target))) {
  throw new Error('Each visible tab must use its matching semantic Lucide icon asset.');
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
const customBackgroundStart = source.indexOf('name = "Background Image ID / URL"');
const miscSettingsButtonStart = source.indexOf('name = "Theme and Background Settings"');
const keybindSectionStart = source.indexOf('name = "Keybind"', customBackgroundStart);
const backgroundDropdown = source.slice(backgroundDropdownStart, customBackgroundStart);
const customBackground = source.slice(customBackgroundStart, keybindSectionStart);
const normalizeBackgroundStart = source.indexOf('local function normalizeBackground(input)');
const normalizeBackgroundEnd = source.indexOf('\n\t\tTabs.Settings:CreateSection', normalizeBackgroundStart);
const normalizeBackground = source.slice(normalizeBackgroundStart, normalizeBackgroundEnd);
const themeSettingsBuildCall = source.indexOf('buildThemeBackgroundSettings()');
const tabsInitialization = source.indexOf('Tabs = fn20()');
if (backgroundHelperImplementation < 0 || backgroundHelperEnd < 0
  || !backgroundHelper.includes('Instance.new("ImageLabel")')
  || !backgroundHelper.includes('windowBackgroundImage.Image = imageId')
  || !backgroundHelper.includes('backgroundImage.ZIndex = math.max(tonumber(Window.main.ZIndex) or 1, 1)')
  || !backgroundHelper.includes('ContentProvider"):PreloadAsync')
  || !backgroundHelper.includes('fetchStatus ~= Enum.AssetFetchStatus.Success')
  || !backgroundHelper.includes('imageToPreload.IsLoaded')
  || backgroundDropdownStart < 0 || customBackgroundStart < 0 || miscSettingsButtonStart < 0 || keybindSectionStart < 0
  || !backgroundDropdown.includes('background = backgrounds[name] or ""')
  || !backgroundDropdown.includes('applyWindowBackground(background)')
  || !customBackground.includes('normalizeBackground(tostring(input or ""))')
  || !customBackground.includes('applyWindowBackground(background)')
  || normalizeBackgroundStart < 0 || normalizeBackgroundEnd < 0
  || !normalizeBackground.includes('^rbxassetid://(%d+)$')
  || !normalizeBackground.includes('assetdelivery.roblox.com')
  || normalizeBackground.includes('value:match("^https?://")')
  || tabsInitialization < 0 || themeSettingsBuildCall < tabsInitialization
  || !source.includes('Window.rfSettings:Select()')
  || !source.includes('["No Background"] = ""')) {
  throw new Error('Theme/background pickers must use loadable Roblox image assets in Settings and remain reachable from the visible shortcut.');
}

const movementInvisibilityToggleStart = source.indexOf('Hub.TouchButtons.InvisibilityToggleControl = Tabs.Movement:CreateToggle({');
const invisibilityButtonOptionStart = source.indexOf('name = "Invisibility Button"', movementInvisibilityToggleStart);
const invisibilityOptionsEnd = source.indexOf('Tabs.Farm:CreateSection({', invisibilityButtonOptionStart);
const invisibilityControls = source.slice(movementInvisibilityToggleStart, invisibilityOptionsEnd);
const invisibilityFunctionStart = source.indexOf('fn36 = function(arg, source)');
const invisibilityFunctionEnd = source.indexOf('\n\tend\nend\n\nHub.MM2StartupDataReady', invisibilityFunctionStart);
const invisibilityFunction = source.slice(invisibilityFunctionStart, invisibilityFunctionEnd);
const invisibilityButtonStateStart = source.indexOf('Hub.InvisibilityButtonState = {');
const invisibilityButtonStateEnd = source.indexOf('\n}', invisibilityButtonStateStart);
const invisibilityButtonState = source.slice(invisibilityButtonStateStart, invisibilityButtonStateEnd);
const touchButtonIconsStart = source.indexOf('\n\tIcons = {', source.indexOf('Hub.TouchButtons = {'));
const touchButtonIconsEnd = source.indexOf('\n\tRemoteIcons = {', touchButtonIconsStart);
const touchButtonIcons = source.slice(touchButtonIconsStart, touchButtonIconsEnd);
const expectedTouchButtonIcons = ['XRay', 'Aimlock', 'Get Gun', 'Bomb Jump', 'Wall Glitch', 'Throw Knife', 'Shoot', 'Fly', 'Invisibility', 'Noclip'];
const missingTouchButtonIcons = expectedTouchButtonIcons.filter((label) => {
  const key = /^[A-Za-z_]\w*$/.test(label)
    ? new RegExp(`^\\s*${label}\\s*=`, 'm')
    : new RegExp(`^\\s*\\[${JSON.stringify(label)}\\]\\s*=`, 'm');
  return !key.test(touchButtonIcons);
});
const avoidMurdererStart = source.indexOf('name = "Avoid Murderer"');
const avoidMurdererEnd = source.indexOf('name = "Avoid Murderer Distance"', avoidMurdererStart);
const avoidMurderer = source.slice(avoidMurdererStart, avoidMurdererEnd);
if (movementInvisibilityToggleStart < 0 || invisibilityButtonOptionStart < movementInvisibilityToggleStart
  || invisibilityOptionsEnd < 0
  || !/name = "Invisibility"[\s\S]*?\}\)\s*\n\nTabs\.Movement:CreateToggle\(\{\s*\n\s*name = "Invisibility Button"/.test(invisibilityControls)
  || /Tabs\.LocalPlayer:CreateToggle\(\{\s*\n\s*name = "Invisibility Button"/.test(source)
  || !source.includes('pcall(control.Set, control, enabled)')
  || !source.includes('SyncingInvisibilityToggle = true')
  || !source.includes('Hub.TouchButtons.UpdateText(Hub.InvisibilityButtonState, "Invisibility", enabled)')
  || !/Invisibility = "eye-off"/.test(source)
  || missingTouchButtonIcons.length > 0
  || invisibilityButtonStateStart < 0
  || !invisibilityButtonState.includes('position = UDim2.new(0.66, 0, 0.62, 0)')
  || invisibilityButtonState.includes('outlineColor = Color3.fromRGB(255, 190, 214)')
  || !source.includes('value = Hub.InvisibilityButtonState.outlineColor or Hub.TouchButtons.Theme.accentColor')
  || /Icons\[arg2\] or "circle"|iconFallback\.default/.test(source)
  || !avoidMurderer.includes('local function releaseAvoidInvisibility()')
  || !avoidMurderer.includes('fn36(false, "avoid-murderer")')
  || !avoidMurderer.includes('distance > triggerDistance + 12')
  || avoidMurderer.indexOf('if avoidMurderer.invisibilityActive then') > avoidMurderer.indexOf('if distance > triggerDistance or')) {
  throw new Error('Invisibility UI, icon mapping, or Avoid Murderer release wiring regressed.');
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
