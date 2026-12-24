import assert from "node:assert/strict";
import { test } from "node:test";
import { catalog as tools } from "./load.ts";
import { findViolations, type Tool } from "./rules.ts";

test("カタログに違反がない", () => {
  assert.equal(tools.filter((t) => t.priority === "S").length, 25);
  assert.deepEqual(findViolations(tools), []);
});

// 検査そのものが働くことの確認。違反のない項目を1か所ずつ壊す。
const ok: Tool = {
  id: "X01", name: "sample", category: "アプリ", kind: "tool", risk: "low", confirm: "none",
  returns: "result", feasibility: "A", priority: "A", summary: "", example: "", approach: "", destination: "",
};

const broken: [string, Partial<Tool>][] = [
  ["形式", { risk: "unknown" as Tool["risk"] }],
  ["ルール1", { risk: "high", confirm: "before_run" }],
  ["ルール2", { returns: "content", risk: "medium" }],
  ["ルール2", { returns: "content", confirm: "before_run" }],
  ["ルール3", { returns: "image", confirm: "before_run" }],
  ["ルール4", { priority: "S", risk: "high", confirm: "every_time" }],
  ["ルール5", { feasibility: "C" }],
  ["ルール6", { name: "x_prepare", confirm: "run_by_user" }],
  ["ルール6", { risk: "high", confirm: "run_by_user" }],
  ["ルール6", { name: "x_prepare" }],
  ["ルール7", { priority: "S", category: "入力" }],
  ["ルール8", { priority: "S", returns: "content", risk: "medium", confirm: "before_run" }],
  ["ルール9", { kind: "internal", confirm: "every_time" }],
  ["ルール9", { priority: "Z" }],
  ["ルール9", { approach: "常駐で監視" }],
];

test("基準の項目には違反がない", () => assert.deepEqual(findViolations([ok]), []));

for (const [rule, change] of broken) {
  test(`${rule}の違反を見つける: ${JSON.stringify(change)}`, () => {
    const found = findViolations([{ ...ok, ...change }]);
    assert.equal(found.length, 1, found.join("\n"));
    assert.ok(found[0].includes(rule), found[0]);
  });
}

test("IDと名前の重複を見つける", () => assert.equal(findViolations([ok, ok]).length, 2));
