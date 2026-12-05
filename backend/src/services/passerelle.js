// Choix de la passerelle de paiement selon backend/.env :
//   PAIEMENT_MODE=konnect     → Konnect (par défaut)
//   PAIEMENT_MODE=stripe      → Stripe en mode test
//   PAIEMENT_MODE=dhmad       → Dhmad (sandbox)
//   PAIEMENT_MODE=simulation  → page de paiement de test intégrée
const konnect = require("./konnect");
const stripe = require("./stripe");
const dhmad = require("./dhmad");
const simulation = require("./paiementSimule");

const estSimulation = () => process.env.PAIEMENT_MODE === "simulation";
function passerelle() {
  if (process.env.PAIEMENT_MODE === "stripe") return stripe;
  if (process.env.PAIEMENT_MODE === "dhmad") return dhmad;
  if (estSimulation()) return simulation;
  return { nom: "konnect", ...konnect };
}

module.exports = { passerelle, estSimulation };
