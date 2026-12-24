import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { test } from "node:test";
import { swift, target } from "./generate.ts";

test("ヘルパー用の一覧が、カタログと揃っている（違えば npm run generate）", () => {
  assert.equal(readFileSync(target, "utf8"), swift);
});
