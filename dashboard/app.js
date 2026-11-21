const OUTPUTS_BASE = "../outputs";

const state = {
  files: new Map(),
  csvCache: new Map(),
  sortState: {},
};

const dataFiles = [
  "dataset_summary.csv",
  "metadata.csv",
  "mcm_family_results.csv",
  "fisher_z_results.csv",
  "module_score_summary.csv",
  "gsea_results.csv",
  "sessionInfo.txt",
];

function isLocalFileMode() {
  return window.location.protocol === "file:";
}

async function bootstrap() {
  bindNavDownloads();
  bindLocalPicker();
  bindFilters();
  await loadAll();
}

function bindLocalPicker() {
  const button = document.getElementById("load-local");
  if (!isLocalFileMode()) {
    button.hidden = true;
    document.getElementById("load-hint").textContent =
      "HTTP mode detected: outputs will load automatically.";
    return;
  }

  button.addEventListener("click", async () => {
    if (!window.showDirectoryPicker) {
      document.getElementById("load-hint").textContent =
        "This browser does not support directory access in file mode. Use a simple local web server instead.";
      return;
    }

    try {
      const dirHandle = await window.showDirectoryPicker();
      state.files.clear();
      state.csvCache.clear();
      for await (const entry of dirHandle.values()) {
        if (entry.kind === "file") {
          state.files.set(entry.name, entry);
        }
      }
      await loadAll();
      document.getElementById("load-hint").textContent =
        "Outputs folder loaded successfully.";
    } catch (error) {
      document.getElementById("load-hint").textContent =
        "Outputs folder selection was cancelled.";
    }
  });
}

function bindNavDownloads() {
  document.querySelectorAll(".download-button").forEach((button) => {
    button.addEventListener("click", async () => {
      const filename = button.dataset.download;
      const blob = await readAsBlob(filename);
      if (!blob) {
        alert(`Unable to load ${filename}. Run the pipeline first or select the outputs folder.`);
        return;
      }

      const url = URL.createObjectURL(blob);
      const link = document.createElement("a");
      link.href = url;
      link.download = filename;
      link.click();
      URL.revokeObjectURL(url);
    });
  });
}

function bindFilters() {
  [
    ["mcm-filter", "mcm-table"],
    ["fisher-filter", "fisher-table"],
    ["gsea-filter", "gsea-table"],
  ].forEach(([inputId, tableId]) => {
    const input = document.getElementById(inputId);
    input.addEventListener("input", () => {
      const shell = document.querySelector(`#${tableId} .table-shell`);
      if (!shell) return;
      const term = input.value.trim().toLowerCase();
      shell.querySelectorAll("tbody tr").forEach((row) => {
        row.hidden = !row.textContent.toLowerCase().includes(term);
      });
    });
  });
}

async function loadAll() {
  await Promise.all([
    renderDatasetSummary(),
    renderSampleBreakdown(),
    renderMcmTable(),
    renderFisherTable(),
    renderModuleSummary(),
    renderGseaTable(),
    renderSessionInfo(),
    loadImages(),
  ]);
}

async function readText(filename) {
  if (state.csvCache.has(filename)) {
    return state.csvCache.get(filename);
  }

  let text;
  if (isLocalFileMode()) {
    const handle = state.files.get(filename);
    if (!handle) return null;
    const file = await handle.getFile();
    text = await file.text();
  } else {
    const response = await fetch(`${OUTPUTS_BASE}/${filename}`);
    if (!response.ok) return null;
    text = await response.text();
  }

  state.csvCache.set(filename, text);
  return text;
}

async function readAsBlob(filename) {
  if (isLocalFileMode()) {
    const handle = state.files.get(filename);
    if (!handle) return null;
    return handle.getFile();
  }

  const response = await fetch(`${OUTPUTS_BASE}/${filename}`);
  if (!response.ok) return null;
  return response.blob();
}

async function getImageUrl(filename) {
  if (isLocalFileMode()) {
    const handle = state.files.get(filename);
    if (!handle) return `${OUTPUTS_BASE}/${filename}`;
    const file = await handle.getFile();
    return URL.createObjectURL(file);
  }
  return `${OUTPUTS_BASE}/${filename}`;
}

function parseCsv(text) {
  if (!text) return [];
  const lines = text.trim().split(/\r?\n/);
  if (!lines.length) return [];
  const headers = splitCsvLine(lines[0]);
  return lines.slice(1).map((line) => {
    const values = splitCsvLine(line);
    return Object.fromEntries(headers.map((header, index) => [header, values[index] ?? ""]));
  });
}

function splitCsvLine(line) {
  const values = [];
  let current = "";
  let inQuotes = false;

  for (let i = 0; i < line.length; i += 1) {
    const char = line[i];
    if (char === '"') {
      if (inQuotes && line[i + 1] === '"') {
        current += '"';
        i += 1;
      } else {
        inQuotes = !inQuotes;
      }
    } else if (char === "," && !inQuotes) {
      values.push(current);
      current = "";
    } else {
      current += char;
    }
  }

  values.push(current);
  return values;
}

function formatNumber(value, digits = 3) {
  const number = Number(value);
  if (Number.isNaN(number)) return value || "NA";
  // Tiny p-values would otherwise all render as 0.0000.
  if (number !== 0 && Math.abs(number) < 10 ** -digits) return number.toExponential(2);
  return number.toFixed(digits);
}

function renderStats(container, items) {
  container.classList.remove("loading");
  container.innerHTML = items
    .map(
      ({ label, value }) => `
        <div class="stat">
          <span class="stat-label">${label}</span>
          <span class="stat-value">${value}</span>
        </div>
      `
    )
    .join("");
}

function renderEmpty(containerId, message) {
  document.getElementById(containerId).innerHTML = `<div class="empty-state">${message}</div>`;
}

async function renderDatasetSummary() {
  const rows = parseCsv(await readText("dataset_summary.csv"));
  if (!rows.length) {
    renderEmpty("dataset-summary", "Run the R pipeline to populate dataset summary metrics.");
    return;
  }
  const summary = rows[0];
  renderStats(document.getElementById("dataset-summary"), [
    { label: "Cancer Type", value: summary.project_id },
    { label: "Tumor Samples", value: summary.n_tumor },
    { label: "Normal Samples", value: summary.n_normal },
    { label: "Source", value: "recount3 / TCGA" },
  ]);
}

async function renderSampleBreakdown() {
  const rows = parseCsv(await readText("metadata.csv"));
  if (!rows.length) {
    renderEmpty("sample-breakdown", "Metadata table not found.");
    return;
  }
  const counts = rows.reduce((acc, row) => {
    acc[row.phenotype] = (acc[row.phenotype] || 0) + 1;
    return acc;
  }, {});

  const summaryRows = Object.entries(counts).map(([group, count]) => ({
    phenotype: group,
    samples: String(count),
  }));

  document.getElementById("sample-breakdown").innerHTML = buildTable(summaryRows, [
    { key: "phenotype", label: "Phenotype" },
    { key: "samples", label: "Samples" },
  ]);
  enableSorting("sample-breakdown");
}

async function renderMcmTable() {
  const rows = parseCsv(await readText("mcm_family_results.csv"));
  if (!rows.length) {
    renderEmpty("mcm-table", "MCM family results not found.");
    return;
  }
  document.getElementById("mcm-table").innerHTML = buildTable(rows, [
    { key: "gene", label: "Gene" },
    { key: "log2FC", label: "log2FC", numeric: true },
    { key: "SE", label: "SE", numeric: true },
    { key: "padj", label: "padj", numeric: true },
    { key: "significant", label: "Significant" },
  ], {
    rowClass: (row) => (row.significant === "Yes" ? "significant" : ""),
    formatters: {
      log2FC: (value) => formatNumber(value),
      SE: (value) => formatNumber(value),
      padj: (value) => formatNumber(value, 4),
    },
  });
  enableSorting("mcm-table");
}

async function renderFisherTable() {
  const rows = parseCsv(await readText("fisher_z_results.csv"));
  if (!rows.length) {
    renderEmpty("fisher-table", "Fisher z-test results not found.");
    return;
  }
  document.getElementById("fisher-table").innerHTML = buildTable(rows, [
    { key: "pair", label: "Pair" },
    { key: "r_tumor", label: "r_tumor", numeric: true },
    { key: "r_normal", label: "r_normal", numeric: true },
    { key: "z_stat", label: "z_stat", numeric: true },
    { key: "p_value", label: "p_value", numeric: true },
    { key: "p_adj", label: "p_adj (BH)", numeric: true },
  ], {
    formatters: {
      r_tumor: (value) => formatNumber(value),
      r_normal: (value) => formatNumber(value),
      z_stat: (value) => formatNumber(value),
      p_value: (value) => formatNumber(value, 4),
      p_adj: (value) => formatNumber(value, 4),
    },
  });
  enableSorting("fisher-table");
}

async function renderModuleSummary() {
  const rows = parseCsv(await readText("module_score_summary.csv"));
  if (!rows.length) {
    renderEmpty("module-summary", "Module score summary not found.");
    return;
  }

  const pValue = rows[0].wilcoxon_p_value;
  const stats = rows.flatMap((row) => ([
    { label: `${row.phenotype} Median`, value: formatNumber(row.median_module_score) },
    { label: `${row.phenotype} N`, value: row.n },
  ]));
  stats.push({ label: "Wilcoxon p", value: formatNumber(pValue, 4) });
  if (rows[0].paired_wilcoxon_p_value) {
    stats.push({ label: `Paired p (${rows[0].n_pairs} pairs)`, value: formatNumber(rows[0].paired_wilcoxon_p_value, 4) });
  }

  renderStats(document.getElementById("module-summary"), stats);
}

async function renderGseaTable() {
  const rows = parseCsv(await readText("gsea_results.csv"));
  if (!rows.length) {
    renderEmpty("gsea-table", "GSEA results not found.");
    return;
  }
  const topRows = rows.slice(0, 20);
  document.getElementById("gsea-table").innerHTML = buildTable(topRows, [
    { key: "Description", label: "Term" },
    { key: "NES", label: "NES", numeric: true },
    { key: "p.adjust", label: "FDR", numeric: true },
    { key: "setSize", label: "Set Size", numeric: true },
  ], {
    formatters: {
      NES: (value) => formatNumber(value),
      "p.adjust": (value) => formatNumber(value, 4),
      setSize: (value) => value,
    },
  });
  enableSorting("gsea-table");
}

async function renderSessionInfo() {
  const text = await readText("sessionInfo.txt");
  document.getElementById("session-info").textContent =
    text || "sessionInfo.txt not found. Run the pipeline to export reproducibility metadata.";
}

async function loadImages() {
  await Promise.all(
    Array.from(document.querySelectorAll("img[data-output]")).map(async (img) => {
      const url = await getImageUrl(img.dataset.output);
      img.addEventListener("load", () => {
        img.classList.add("loaded");
        const skeleton = img.parentElement.querySelector(".skeleton");
        if (skeleton) skeleton.remove();
      }, { once: true });
      img.addEventListener("error", () => {
        const skeleton = img.parentElement.querySelector(".skeleton");
        if (skeleton) {
          skeleton.classList.remove("skeleton");
          skeleton.classList.add("empty-state");
          skeleton.textContent = `Missing ${img.dataset.output}`;
        }
      }, { once: true });
      img.src = url;
    })
  );
}

function buildTable(rows, columns, options = {}) {
  const formatters = options.formatters || {};
  const rowClass = options.rowClass || (() => "");

  const headers = columns
    .map(
      (column) =>
        `<th data-key="${column.key}" data-numeric="${column.numeric ? "true" : "false"}">${column.label}</th>`
    )
    .join("");

  const body = rows
    .map((row) => {
      const cells = columns
        .map((column) => {
          const formatter = formatters[column.key] || ((value) => value || "NA");
          return `<td>${formatter(row[column.key])}</td>`;
        })
        .join("");
      return `<tr class="${rowClass(row)}">${cells}</tr>`;
    })
    .join("");

  return `
    <div class="table-shell">
      <table>
        <thead><tr>${headers}</tr></thead>
        <tbody>${body}</tbody>
      </table>
    </div>
  `;
}

function enableSorting(containerId) {
  const container = document.getElementById(containerId);
  const table = container.querySelector("table");
  if (!table) return;

  table.querySelectorAll("th").forEach((header, index) => {
    header.addEventListener("click", () => {
      const tbody = table.querySelector("tbody");
      const rows = Array.from(tbody.querySelectorAll("tr"));
      const key = `${containerId}-${index}`;
      const ascending = !state.sortState[key];
      state.sortState[key] = ascending;
      const numeric = header.dataset.numeric === "true";

      rows.sort((a, b) => {
        const aValue = a.children[index].textContent.trim();
        const bValue = b.children[index].textContent.trim();
        if (numeric) {
          return ascending ? Number(aValue) - Number(bValue) : Number(bValue) - Number(aValue);
        }
        return ascending ? aValue.localeCompare(bValue) : bValue.localeCompare(aValue);
      });

      tbody.replaceChildren(...rows);
    });
  });
}

bootstrap();
