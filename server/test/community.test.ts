import { test } from "node:test";
import assert from "node:assert/strict";
import { likePattern } from "../src/community.ts";

test("từ khoá tìm kiếm: ký tự đại diện của LIKE bị vô hiệu, rỗng thì không lọc", () => {
  assert.equal(likePattern("cơm"), "%cơm%");
  assert.equal(likePattern(" giảm 50%_ "), "%giảm 50\\%\\_%");
  assert.equal(likePattern("a\\b"), "%a\\\\b%");
  assert.equal(likePattern("   "), null);
  assert.equal(likePattern(undefined), null);
});
