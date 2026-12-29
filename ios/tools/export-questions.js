#!/usr/bin/env node
const fs = require("fs");
const path = require("path");
const vm = require("vm");

const root = path.join(__dirname, "..", "..");
const source = path.join(root, "data", "questions.js");
const target = path.join(root, "ios", "FamilleEnOr", "Resources", "questions.json");

const context = { window: {} };
vm.createContext(context);
vm.runInContext(fs.readFileSync(source, "utf8"), context);

const bank = context.window.QUESTION_BANK;
fs.writeFileSync(target, JSON.stringify(bank, null, 2) + "\n");

const total = (questions) => questions.reduce((sum, question) => sum + question.answers.length, 0);
const totals = (question) => question.answers.reduce((sum, answer) => sum + answer.points, 0);

bank.rounds.forEach((round, index) => {
  const bad = round.questions.filter((question) => totals(question) !== 100);
  console.log(
    `manche ${index + 1} (×${round.multiplier}) : ${round.questions.length} questions, ` +
      `${total(round.questions)} réponses${bad.length ? `, ${bad.length} total(aux) ≠ 100` : ""}`
  );
});
const badFinal = bank.final.filter((question) => totals(question) !== 100);
console.log(
  `face à face : ${bank.final.length} questions, ${total(bank.final)} réponses` +
    (badFinal.length ? `, ${badFinal.length} total(aux) ≠ 100` : "")
);
console.log(`questions.json écrit (${fs.statSync(target).size} octets)`);
