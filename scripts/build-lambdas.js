
const fs = require("node:fs");
const path = require("node:path");
const { execFileSync } = require("node:child_process");

const root = path.resolve(__dirname, "..");

const lambdas = [
  {
    name: "sweeper",
    files: [
      ["workers/sweeper/index.js", "sweeper/index.js"],
      ["workers/shared/jobs.js", "shared/jobs.js"],
    ],
  },
  {
    name: "dispatcher",
    files: [
      ["workers/dispatcher/index.js", "dispatcher/index.js"],
    ],
  },
  {
    name: "reconciler",
    files: [
      ["workers/reconciler/index.js", "reconciler/index.js"],
      ["workers/shared/jobs.js", "shared/jobs.js"],
    ],
  },
];

for (const lambda of lambdas) {
  const outputDir = path.join(root, "lambda-packages", lambda.name);
  const manifestDir = path.join(__dirname, `${lambda.name}-package`);

  console.log(`Building ${lambda.name}...`);

  // Recreate the generated deployment package
  fs.rmSync(outputDir, { recursive: true, force: true });
  fs.mkdirSync(outputDir, { recursive: true });

  // Copy source files from workers/
  for (const [source, destination] of lambda.files) {
    const dest = path.join(outputDir, destination);

    fs.mkdirSync(path.dirname(dest), { recursive: true });
    fs.copyFileSync(path.join(root, source), dest);
  }

  // Copy tracked dependency manifests
  for (const filename of ["package.json", "package-lock.json"]) {
    fs.copyFileSync(
      path.join(manifestDir, filename),
      path.join(outputDir, filename)
    );
  }

  // Install production dependencies
  const npm = process.platform === "win32" ? "npm.cmd" : "npm";

  execFileSync(npm, ["ci", "--omit=dev"], {
    cwd: outputDir,
    stdio: "inherit",
    shell: process.platform === "win32",
  });

  console.log(`${lambda.name} package built successfully.`);
}

console.log("All Lambda packages built successfully.");
