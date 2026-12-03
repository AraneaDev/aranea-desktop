import assert from "node:assert/strict"
import { test } from "node:test"

import { githubSlug } from "./slug.mjs"

test("githubSlug gives the anchor GitHub gives", () => {
  for (const [text, slug] of [
    ["Get started", "get-started"],
    ["What's new?", "whats-new"],
    ["`file_context` (v2): a-b!", "file_context-v2-a-b"],
    ["A & B", "a--b"],
    ["Network, Audio, and System", "network-audio-and-system"],
    ["Über Café 2", "über-café-2"],
    ["Café Guide", "café-guide"],
    ["Hello 🚀 World", "hello--world"]
  ]) {
    assert.equal(githubSlug(text), slug, text)
  }
})
