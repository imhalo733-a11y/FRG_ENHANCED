// FRG_ENHANCED — prova dal vivo del client (strumento di sviluppo, GPL-3.0).
//
// Guida il client Godot preparato da avvia.sh come farebbe un giocatore, tramite Godot MCP Runtime:
// legge un elenco di passi da un file JSON e li esegue in ordine. Passi possibili:
//   {"clic": "Inizia la partita"}  clic sul primo pulsante visibile che contiene quel testo
//   {"attendi": 3000}              attesa in millisecondi (animazioni, risposte del ponte)
//   {"foto": "tavolo"}             foto della finestra in FRG_FOTO/tavolo.png
//   {"pulsanti": true}             stampa i testi dei pulsanti visibili (per scegliere il prossimo clic)
//   {"tasto": "Escape"}            pressione di un tasto (nomi KEY_* di Godot senza prefisso)
// Esempio: xvfb-run -a -s "-screen 0 1920x1080x24" node strumenti/prova-dal-vivo/passi.mjs passi.json
//
// I nodi del client sono creati da codice e non hanno nomi propri, quindi i pulsanti si cercano per testo
// (il loro, o quello delle scritte che contengono).
import { Client } from "@modelcontextprotocol/client";
import { StdioClientTransport } from "@modelcontextprotocol/client/stdio";
import fs from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";

const QUI = path.dirname(fileURLToPath(import.meta.url));
const LAVORO = process.env.FRG_PROVA_DIR || "/tmp/frg-prova";
const PROGETTO = path.join(LAVORO, "client");
const FOTO = process.env.FRG_FOTO || path.join(LAVORO, "foto");
const godot = fs.readdirSync(path.join(LAVORO, "godot")).find((f) => f.endsWith("_linux.x86_64"));
if (!godot || process.argv.length < 3) {
  console.error("Uso: node passi.mjs passi.json (dopo avvia.sh)");
  process.exit(2);
}
const passi = JSON.parse(fs.readFileSync(process.argv[2], "utf8"));
fs.mkdirSync(FOTO, { recursive: true });

const trasporto = new StdioClientTransport({
  command: "node",
  args: [path.join(QUI, "node_modules/godot-mcp-runtime/dist/index.js")],
  env: { ...process.env, GODOT_PATH: path.join(LAVORO, "godot", godot) },
  stderr: "ignore",
});
const mcp = new Client({ name: "frg-prova-dal-vivo", version: "1" });
await mcp.connect(trasporto);

async function chiama(nome, argomenti) {
  const r = await mcp.callTool({ name: nome, arguments: argomenti }, { timeout: 120000 });
  const testo = r.content.filter((x) => x.type === "text").map((x) => x.text).join("\n");
  if (r.isError) throw new Error(`${nome}: ${testo}`);
  return JSON.parse(testo);
}
const attendi = (ms) => new Promise((r) => setTimeout(r, ms));
async function pulsantiVisibili() {
  const { elements } = await chiama("get_ui_elements", {});
  // Un pulsante senza testo proprio (come quelli del menu) prende il testo delle scritte che contiene.
  return elements
    .filter((e) => e.type === "Button" && e.visible && e.onScreen && !e.disabled)
    .map((e) => ({
      ...e,
      text: e.text || elements.filter((f) => f.path.startsWith(e.path + "/") && f.text).map((f) => f.text).join(" · "),
    }));
}

let esito = 0;
try {
  await chiama("run_project", { projectPath: PROGETTO });
  await attendi(3000);
  for (const passo of passi) {
    if (passo.clic) {
      const p = (await pulsantiVisibili()).find((e) => (e.text || "").includes(passo.clic));
      if (!p) throw new Error(`nessun pulsante visibile con «${passo.clic}»`);
      await chiama("simulate_input", { actions: [{ type: "click_element", element: p.path }] });
      console.log(`clic: ${p.text}`);
    } else if (passo.attendi) {
      await attendi(passo.attendi);
    } else if (passo.foto) {
      const r = await chiama("take_screenshot", { responseMode: "path_only" });
      const dove = path.join(FOTO, `${passo.foto}.png`);
      fs.copyFileSync(r.path, dove);
      console.log(`foto: ${dove}${r.stats?.likelyBlank ? " (sembra vuota)" : ""}`);
    } else if (passo.pulsanti) {
      console.log("pulsanti: " + (await pulsantiVisibili()).map((e) => e.text || "(senza testo)").join(" | "));
    } else if (passo.tasto) {
      await chiama("simulate_input", { actions: [{ type: "key", key: passo.tasto }] });
    } else {
      throw new Error(`passo sconosciuto: ${JSON.stringify(passo)}`);
    }
  }
} catch (errore) {
  console.error(`[prova] ${errore.message}`);
  esito = 1;
} finally {
  const uscita = await chiama("get_debug_output", {}).catch(() => null);
  const errori = (uscita?.errors || []).filter((r) => /SCRIPT ERROR|Parse Error/.test(r));
  if (errori.length) {
    console.error("[prova] errori di script nel client:\n" + errori.join("\n"));
    esito = 1;
  }
  await chiama("stop_project", {}).catch(() => {});
  await mcp.close();
}
process.exit(esito);
