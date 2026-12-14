# TouristicTax

**Gestoria fiscal digital verticalitzada per a allotjaments turístics.**

TouristicTax és un servei professional de gestió fiscal amb plataforma pròpia. No és una gestoria generalista, un PMS, un motor de reserves ni una eina d'autoliquidació sense assessor.

## Proposta de valor

El titular aporta les dades i la documentació. L'assessor determina les obligacions aplicables, revisa els càlculs i tramita les declaracions amb la representació o autorització necessària. El client pot consultar l'estat i descarregar els justificants.

## MVP proposat

1. Alta del client i diagnòstic fiscal: perfil del titular, residència, activitat, allotjaments i canals de comercialització.
2. Fitxa d'allotjament i arxiu documental privat: ingressos, despeses, liquidacions i justificants.
3. Tauler professional: clients, obligacions, tasques, terminis i documentació pendent.
4. Flux de declaració: pendent de dades → en preparació → revisió professional → autorització quan correspongui → presentació → justificant.
5. Portal del client: calendari personalitzat, estat dels tràmits, comunicació amb l'assessor i documents.
6. Contractació i quotes recurrents segons abast, subjectes a validació comercial.

## Principis de disseny

- Separació entre client i assessor; mínim privilegi, MFA i aïllament de dades.
- Registre d'auditoria, versions de documents, còpies de seguretat i proves de restauració.
- Regles fiscals versionades per jurisdicció, data d'efectes i perfil. Cap obligació s'assigna universalment.
- Cap presentació tributària automàtica sense validació del procediment, permisos i revisió professional.
- Integracions amb plataformes de reserves, OCR i pagaments només després de validar-ne la necessitat i seguretat.
- Minimització de dades; informació legal i contractació del servei abans de recollir documentació real.

## Arquitectura proposada, no implementada

Frontend web adaptable; desplegament Vercel; autenticació, base de dades i arxiu privat Supabase; Stripe per a quotes si es confirma. Cap d'aquests serveis està connectat en aquesta versió.

## Estat actual

Landing estàtica en castellà, amb disseny responsive, formulari desactivat i noindex. Tarifes, jurisdiccions, identitat legal, contingut tributari i condicions comercials pendents de validar. Àrea privada real, backend i presentació telemàtica encara no implementats. Hi ha una demostració funcional sense persistència ni autenticació.

## Previsualització local

Obrir index.html al navegador, o executar `python3 -m http.server 8000` i obrir http://localhost:8000.


## Demostració funcional (fase 0)

Des del directori arrel, executa `python3 -m http.server 8000` i obre http://localhost:8000/demo/ (no obrir directament el fitxer, perquè usa mòduls JavaScript).

- Diagnòstic orientatiu per a perfils ficticis: titular, serveis, intermediació, allotjaments i territori.
- Vista client: allotjaments, resum econòmic i estat de l'expedient fictici.
- Vista assessor: flux seqüencial amb confirmació de documentació, revisió, autorització i justificant fictici; historial temporal.
- Cap dada real, emmagatzematge persistent, càrrega de fitxers, autenticació ni tramesa a l'AEAT.

Proves de domini amb Node.js: `node --test demo/domain.test.mjs`. Sense dependències de tercers.

Abans de producció: model de dades i aïllament, autenticació i MFA, permisos per rol, auditoria persistent, gestió documental privada, validació fiscal i revisió de seguretat. La demo pública no constitueix el portal privat ni un mecanisme de presentació.

## F1 — Seguretat i arquitectura

Vegeu [arquitectura i model d'amenaces](docs/architecture-security.md), [SQL de referència](db/f1-security-baseline.sql) i [proves d'aïllament](db/tests/f1-isolation.sql). La fase F1 està en desenvolupament: SQL no aplicat ni provat en una instància real. No utilitzar amb dades tributàries reals.
