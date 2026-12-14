/* Demo only: candidates for review, not validated tax rules. */
export function diagnose(input) {
  const {holder,services,channel,units,territory}=input;
  if(!["resident","nonresident","company","unknown"].includes(holder)||!["yes","no","unknown"].includes(services)||!["platform","direct","both","unknown"].includes(channel)||!["one","several","unknown"].includes(units)||!["catalonia","other","unknown"].includes(territory)) throw new Error("Perfil incompleto o no válido");
  const items=[];
  items.push({name:({resident:"IRPF",nonresident:"IRNR y residencia fiscal",company:"Impuesto sobre Sociedades",unknown:"Identificación del titular y residencia fiscal"})[holder],reason:"Determinar régimen aplicable, calificación de ingresos y gastos."});
  items.push({name:"IVA",reason:services==="yes"?"Revisar la naturaleza de los servicios de hostelería y el tratamiento del IVA.":services==="no"?"Revisar la exención o tributación del alojamiento y posibles operaciones accesorias.":"Identificar qué servicios se prestan durante la estancia."});
  items.push({name:"Obligaciones censales",reason:"Comprobar si corresponde alta o modificación y sus datos."});
  items.push({name:"Tributación turística territorial",reason:territory==="catalonia"?"Revisar la normativa y el ámbito territorial aplicables en Cataluña.":"Identificar el territorio y comprobar sus posibles obligaciones específicas."});
  if(channel!=="direct")items.push({name:"Facturas y comisiones de intermediarios",reason:"Revisar el intermediario, su establecimiento, las comisiones y la documentación; no asumir un tratamiento de IVA."});
  if(units!=="one")items.push({name:"Gestión por alojamiento",reason:"Verificar número de inmuebles, titularidad e imputación de ingresos y gastos."});
  return items;
}

export function advance(state,checks) {
  const stages=["pending","preparing","review","authorization","ready","recorded"];
  if(!stages.includes(state))throw new Error("Estado no válido");
  if(state==="recorded")throw new Error("Expediente cerrado");
  if(state==="pending"&&!checks.documents)throw new Error("Confirma la recepción de los documentos de ejemplo.");
  if(state==="review"&&!checks.review)throw new Error("Confirma la revisión profesional simulada.");
  if(state==="authorization"&&!checks.authorization)throw new Error("Confirma la autorización simulada.");
  if(state==="ready"&&!checks.receipt)throw new Error("Confirma el justificante ficticio. No se realizará ninguna presentación.");
  return stages[stages.indexOf(state)+1];
}
