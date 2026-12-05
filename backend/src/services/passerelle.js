// Passerelle de paiement unique : DHMAD (sandbox : https://sandbox.dhmad.tn/api/v1).
const dhmad = require("./dhmad");

const passerelle = () => dhmad;

module.exports = { passerelle };