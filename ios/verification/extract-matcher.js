#!/usr/bin/env node
const fs = require("fs");
const path = require("path");

const source = path.join(__dirname, "..", "..", "app.js");
const target = path.join(__dirname, "matcher-ref.js");
const code = fs.readFileSync(source, "utf8");

const start = code.indexOf("const MATCH_THRESHOLD");
const end = code.indexOf("/* ---------- Audio ---------- */");
if (start < 0 || end < 0) {
  throw new Error("Bloc de reconnaissance introuvable dans app.js");
}

let block = code.slice(start, end);
const findAnswer = block.indexOf("function findAnswer(proposal)");
if (findAnswer < 0) {
  throw new Error("findAnswer introuvable dans app.js");
}
block = block.slice(0, findAnswer);

const wrapper = `${block}
function findAnswerIn(question, proposal) {
    let bestIndex = null;
    let bestScore = 0;
    question.answers.forEach(function (answer, index) {
        const score = answerScore(proposal, answer);
        if (score >= MATCH_THRESHOLD && score > bestScore) {
            bestScore = score;
            bestIndex = index;
        }
    });
    return bestIndex;
}
module.exports = {
    similarity: similarity,
    answerScore: answerScore,
    normalize: normalize,
    findAnswerIn: findAnswerIn
};
`;

fs.writeFileSync(target, wrapper);
console.log("matcher-ref.js écrit depuis app.js");
