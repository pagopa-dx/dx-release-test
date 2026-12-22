import { execFile } from 'child_process';
import { mkdtemp, readFile, rm } from 'fs/promises';
import { tmpdir } from 'os';
import { join } from 'path';
import { promisify } from 'util';

// scripts/publish-token-scope.ts
var isName = (value) => typeof value === "string" && /^[\w.-]+$/.test(value);
function getPublishTokenScope(graph, projects) {
  const scoped = /* @__PURE__ */ new Map();
  for (const project of projects) {
    const token = graph.graph.nodes[project]?.data?.targets?.["nx-release-publish"]?.metadata?.githubToken;
    if (token === void 0) continue;
    if (!isName(token.owner) || !isName(token.repository)) {
      throw new Error(`${project} declares an invalid githubToken`);
    }
    scoped.set(project, { owner: token.owner, repository: token.repository });
  }
  const owners = [...new Set([...scoped.values()].map((t) => t.owner))];
  if (owners.length > 1) {
    throw new Error(`Scoped publishers must share one owner: ${owners}`);
  }
  return {
    otherProjects: [...new Set(projects)].filter((p) => !scoped.has(p)),
    owner: owners[0] ?? "",
    repositories: [...new Set([...scoped.values()].map((t) => t.repository))],
    tokenProjects: [...scoped.keys()]
  };
}
if (import.meta.url === `file://${process.argv[1]}`) {
  const directory = await mkdtemp(join(tmpdir(), "nx-graph-"));
  const file = join(directory, "graph.json");
  try {
    await promisify(execFile)("npx", ["nx", "graph", `--file=${file}`]);
    const scope = getPublishTokenScope(
      JSON.parse(await readFile(file, "utf8")),
      String(process.env.projects).split(",")
    );
    process.stdout.write(
      `other-projects=${scope.otherProjects}
token-projects=${scope.tokenProjects}
owner=${scope.owner}
repositories=${scope.repositories}
`
    );
  } finally {
    await rm(directory, { force: true, recursive: true });
  }
}

export { getPublishTokenScope };
