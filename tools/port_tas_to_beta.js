const fs = require('fs');
const path = require('path');

const root = path.resolve(__dirname, '..');
const beta = fs.readFileSync(path.join(root, 'mod', 'beta_clean_Main.as'), 'utf8');
const mod = fs.readFileSync(path.join(root, 'mod', 'tas_source_Main.as'), 'utf8');

function extractTasBlocks(src) {
  const lines = src.split(/\r?\n/);
  const blocks = [];
  let i = 0;
  while (i < lines.length) {
    const line = lines[i];
    const m = line.match(/^\s*(public|protected|private)\s+static\s+(var|function|const)\s+(tas[A-Za-z0-9_]*|TAS_[A-Za-z0-9_]*)\b/);
    if (m) {
      const start = i;
      // capture until matching brace balance ends for functions, or semicolon for vars
      let brace = 0, sawBrace = false;
      let j = i;
      while (j < lines.length) {
        const l = lines[j];
        let inStr = false, strCh = '', esc = false, inLineComment = false;
        for (let k = 0; k < l.length; k++) {
          const ch = l[k];
          const next = l[k + 1];
          if (inLineComment) break;
          if (inStr) {
            if (esc) { esc = false; continue; }
            if (ch === '\\') { esc = true; continue; }
            if (ch === strCh) { inStr = false; }
            continue;
          }
          if (ch === '/' && next === '/') { inLineComment = true; break; }
          if (ch === '"' || ch === "'") { inStr = true; strCh = ch; continue; }
          if (ch === '{') { brace++; sawBrace = true; }
          else if (ch === '}') { brace--; }
        }
        j++;
        if (sawBrace) { if (brace <= 0) break; }
        else { if (l.includes(';')) break; }
      }
      blocks.push(lines.slice(start, j).join('\n'));
      i = j;
      continue;
    }
    i++;
  }
  return blocks;
}

const tasBlocks = extractTasBlocks(mod);
if (tasBlocks.length === 0) throw new Error('no tas blocks');

let out = beta;
// add imports
const importAnchor = 'import flash.utils.getTimer;';
if (out.includes(importAnchor) && !out.includes('import flash.external.ExternalInterface;')) {
  out = out.replace(
    importAnchor,
    importAnchor + '\n   import flash.external.ExternalInterface;\n   import flash.ui.Keyboard;\n   import flash.events.KeyboardEvent;'
  );
}
// insert tas blocks before last closing brace of class
function findClassCloseBrace(s) {
  // Find the class Main { ... } closing brace (second-to-last } when file ends with package+class closes)
  let last = s.lastIndexOf('}');
  if (last < 0) return -1;
  // if there's another } before it (skipping whitespace) this is likely package close; use the previous one
  let prev = s.lastIndexOf('}', last - 1);
  // confirm: text between prev and last is only whitespace
  if (prev >= 0 && s.slice(prev + 1, last).trim() === '') return prev;
  return last;
}
const lastBrace = findClassCloseBrace(out);
if (lastBrace < 0) throw new Error('no brace');
out = out.slice(0, lastBrace) + '\n      // ---- TAS PORT BEGIN ----\n' + tasBlocks.join('\n\n') + '\n      // ---- TAS PORT END ----\n' + out.slice(lastBrace);

// add tick hook after deltaTurboMult calc
const hookNeedle = 'var _loc2_:Number = this._frameDelta * this._deltaTurboMult;';
if (out.includes(hookNeedle) && !out.includes('Main.tasOnTick();')) {
  out = out.replace(
    hookNeedle,
    'var _loc2_:Number = this._frameDelta * this._deltaTurboMult;\n' +
    '         if(Main.tasUseFixedDelta) { _loc2_ = Number(Main.tasFixedDelta) * this._deltaTurboMult; }\n' +
    '         try { Main.tasOnTick(); } catch(eTasTick:Error) { }'
  );
}

// hook originalBalance from loader params (for Ruffle/web checkbox)
const ctorNeedle = 'loaderInfo.uncaughtErrorEvents.addEventListener(UncaughtErrorEvent.UNCAUGHT_ERROR,this.uncaughtErrorHandler);';
if (out.includes(ctorNeedle) && !out.includes('PoriginalBalance')) {
  out = out.replace(
    ctorNeedle,
    ctorNeedle + '\n         try { var _obp:Object = loaderInfo.parameters; if(_obp && (String(_obp.PoriginalBalance) == "1" || String(_obp.originalBalance) == "1")) { src.system.Global.originalBalance = true; } } catch(_eob:Error) { }'
  );
}

const outPath = path.join(root, 'mod', 'scripts', 'src', 'Main.as');
fs.mkdirSync(path.dirname(outPath), { recursive: true });
fs.writeFileSync(outPath, out);
console.log('ok blocks=', tasBlocks.length, 'len=', out.length, '->', outPath);
