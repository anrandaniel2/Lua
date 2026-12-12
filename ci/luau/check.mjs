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
