import { readFile } from 'node:fs/promises';
import { fileURLToPath } from 'node:url';
import { Lua } from '@luau-rs/luau';

const scriptPath = fileURLToPath(new URL('../../Mm2.luau.txt', import.meta.url));
const source = await readFile(scriptPath, 'utf8');
const lua = await Lua.create({ sandbox: true });

try {
  const bytecode = lua.compile(source);
  if (bytecode.byteLength === 0) {
    throw new Error('the compiler returned empty bytecode');
  }
  console.log(`Luau syntax check passed (${source.length} source bytes, ${bytecode.byteLength} bytecode bytes).`);
} catch (error) {
  console.error(`Luau syntax check failed: ${error?.message ?? error}`);
  process.exitCode = 1;
}
