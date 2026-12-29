#!/usr/bin/env node
const fs = require("fs");
const path = require("path");
const reference = require(path.join(__dirname, "matcher-ref.js"));

const bankPath = path.join(__dirname, "..", "FamilleEnOr", "Resources", "questions.json");
const bank = JSON.parse(fs.readFileSync(bankPath, "utf8"));

const questions = [];
bank.rounds.forEach((round) => round.questions.forEach((question) => questions.push(question)));
bank.final.forEach((question) => questions.push(question));

function variants(form) {
  const list = [form, form.toUpperCase(), form.toLowerCase()];
  list.push(form.normalize("NFD").replace(/[\u0300-\u036f]/g, ""));
  list.push("le " + form, "dans " + form, form + " !", "  " + form + "  ");
  list.push("je pense que c'est " + form);
  list.push("c'est " + form.toLowerCase());
  if (form.length > 3) {
    list.push(form.slice(0, -1), form.slice(0, -2) + form.slice(-1));
  }
  list.push(form.replace(/\s+/g, " ").trim());
  return list;
}

const proposals = new Set();
questions.forEach((question) =>
  question.answers.forEach((answer) =>
    [answer.text].concat(answer.aliases || []).forEach((form) =>
      variants(form).forEach((variant) => proposals.add(variant))
    )
  )
);
[
  "", " ", "xyz", "un canapé", "la télévision", "42", "cœur", "coeur", "boulot",
  "au boulot", "WC", "l'autoradio", "les clés de la voiture", "ma voiture",
  "voiture", "dormir le matin", "être", "très", "…", "à la plage", "plage",
  "l'plage", "QQQQQQQ", "sport", "faire du sport tous les jours"
].forEach((value) => proposals.add(value));

const list = Array.from(proposals);
const picks = questions.map((question) => list.map((proposal) => reference.findAnswerIn(question, proposal)));

const sims = {};
[0, 1, 12].forEach((questionIndex) => {
  const question = questions[questionIndex];
  sims[questionIndex] = question.answers.map((answer) => {
    const forms = [answer.text].concat(answer.aliases || []);
    return forms.map((form) => list.map((proposal) => reference.similarity(proposal, form)));
  });
});

const normals = list.map((proposal) => reference.normalize(proposal));

fs.writeFileSync(
  path.join(__dirname, "expected.json"),
  JSON.stringify({ questions, proposals: list, picks, sims, normals }, null, 1)
);
console.log(
  `expected.json écrit : ${questions.length} questions, ${list.length} propositions, ${questions.length * list.length} comparaisons`
);
