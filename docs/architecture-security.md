# F1 — Arquitectura de seguretat i confidencialitat

Estat: fonaments SQL implementats al repositori, pendents d'execució en Supabase de desenvolupament. No utilitzar amb dades reals.

## Decisions d'arquitectura

- Un tenant representa una unitat contractual/fiscal del client; diversos immobles no creen diversos tenants. Cada membre és assignat explícitament a un tenant. Un assessor no és un administrador global.
- Separació entre web comercial i aplicació autenticada. Aplicació prevista: React/TypeScript amb una capa de servidor (BFF) a Vercel; Supabase Auth/PostgreSQL/Storage en regió UE, subjecte a confirmació contractual. No s'ha instal·lat cap SDK encara.
- Producció, proves i desenvolupament separats físicament en projectes i credencials diferents. Cap còpia de dades reals en entorns no productius.
- Dades de client només accessibles amb sessió verificada, MFA AAL2 i assignació activa consultada en base de dades; mai autorització basada en user_metadata, paràmetres enviats pel client o un rol de la UI.
- Taules exposades: RLS i FORCE RLS, permisos explícits, anon sense accés. F1 només SELECT; cap escriptura de navegador. Els FK compostos (tenant_id, id) impedeixen enllaços entre tenants. Cap API d'escriptura ni canvi d'estat de declaracions encara.
- Membres i auditoria en esquema tt_private, que NO s'ha d'incloure a la llista d'esquemes exposats pel Data API. Les funcions de consulta/trigger SECURITY DEFINER tenen search_path fix i drets explícits; verificar propietari i permisos abans de desplegar.
- Rols client, advisor, reviewer només sobre tenants assignats. F1 comparteixen permisos de lectura del subconjunt visible al client; notes internes, informació d'equip i potestats de revisió diferenciades encara no implementades. Administració de membres fora de la UI, a través d'un procés auditat i restringit. Revocar assignació bloqueja les consultes posteriors, no revoca còpies ja descarregades.
- L'accés a Storage està completament tancat a anon/authenticated, fins i tot si s'afegeixen polítiques permissives. Els buckets privats tt-quarantine i tt-vault no estan disponibles al públic. La futura càrrega es farà pel servidor: validar mida, tipus real, contingut i autorització, nom opac tenant/document, escaneig en quarantena, publicació només si net, hash i versió immutable. No enviar dades a OCR/IA sense anàlisi i contracte. El servidor de descàrrega comprovarà autorització actual i estat clean per cada sol·licitud, sense URLs permanents ni cache compartida; preferir streaming autenticat. Cap component d'aquesta capa està implementat encara.
- Claus secretes i service_role exclusivament en entorn servidor restringit; la clau pot saltar RLS: mai usar-la per confiar en identificadors de l'usuari sense comprovació explícita. Preferir operacions amb JWT de l'usuari per lectures. Validar JWT amb Auth i revocació de sessió en operacions sensibles; tancament de sessions, expiració i MFA obligatoris. Invitació controlada, registre públic i anònim desactivats en configuració d'Auth abans de producció.
- Audit triggers registren mutacions i actor quan existeix context Auth. No registren dades tributàries en clar ni permeten edició a usuaris. No són un registre immutable davant administradors de BD; cal registre separat, correlació d'operació, identificador d'entitat i esdeveniments d'accés/descàrrega/autenticació. Les lectures NO es registren en aquesta F1.
- Cifrat TLS en trànsit i cifrat en repòs verificat amb proveïdors. Estudiar cifrat de camp i claus separades per a identificadors fiscals i fitxers, segons model d'amenaces; no afirmar que està implementat. Cap NIF, IBAN, credencial tributària o fitxer real en logs o Git. No guardar credencials de l'AEAT.
- Flux fiscal: la UI no presenta declaracions; les transicions s'hauran d'imposar al servidor/BD amb rol assignat, revisió, autorització quan escaigui, control de concurrència i justificants. No considerar el camp status una màquina d'estats segura fins que es desplegui aquesta capa.

## Model implementat

| Entitat | Funció |
|---|---|
| tt_tenants | client/unitat contractual |
| tt_private.memberships | usuari, tenant, rol, vigència |
| tt_properties | allotjaments |
| tt_fiscal_cases | expedients i períodes |
| tt_ledger_entries | ingressos/despeses en cèntims d'euro |
| tt_documents | metadades i estat d'escaneig |
| tt_private.audit_events | registre de mutacions mínim |

## Amenaces i proves de sortida

| Amenaça | Control F1 | Verificació pendent |
|---|---|---|
| IDOR entre clients | RLS + FK compost | SQL de dos tenants i peticions REST |
| Assessor no assignat | assignació viva per tenant | revocació i prova amb JWT vigent |
| MFA eludit | AAL2 en RLS | prova Auth real amb AAL1/AAL2 |
| Escalada de rol | taula privada sense permisos | proves REST i SQL |
| Escriptura directa | només SELECT | intents INSERT/PATCH/DELETE |
| Accés a arxius | buckets privats, polítiques restrictives | proves Storage amb JWT i URL |
| Secrets/logs | cap clau al repo | escaneig CI i revisió desplegament |
| Pèrdua de dades | disseny de còpies | còpia BD i objectes, restauració en entorn aïllat |
| Abús de credencial privilegiada | cap client privilegiat | disseny BFF, secrets i auditoria externa |
| Injecció, XSS, CSRF, SSRF | arquitectura pendent | validació, capçaleres, CSP, tests i revisió |

## Privacitat i producció

Inventari de tractaments i responsabilitats (responsable/encarregat segons servei), base jurídica i informació als interessats, contractes d'encàrrec i subencarregats, transferències internacionals, terminis de conservació diferenciats per classe documental i obligació fiscal, exercici de drets, resposta a incidents i valoració de necessitat d'AIPD. No s'afirma conformitat RGPD/LOPDGDD per haver implementat RLS. Requereix revisió jurídica i tècnica abans de producció. Definir procediment de retenció i esborrat segur, incloent còpies i bloquejos legals.

## Execució controlada

1. Crear projecte Supabase de desenvolupament buit i separat, sense clients reals. Confirmar regió, configuració Auth i Data API, privilegis del rol de migració i RLS de storage.objects.
2. Amb CLI instal·lada, consultar ajuda i versió. Crear una migració amb el CLI, incorporar el SQL revisat de db/f1-security-baseline.sql i aplicar-la únicament a la instància de desenvolupament. Aquest fitxer és SQL de referència, NO una migració CLI registrada.
3. Executar db/tests/f1-isolation.sql amb psql, rol de migració i ON_ERROR_STOP=1 contra la BD descartable. El test crea identitats sintètiques dins una transacció que reverteix. No executar contra producció.
4. Executar advisors, inspeccionar grants/policies, comprovar l'accés real Auth/REST/Storage i provar còpies i restauració. No desplegar fins a completar els controls.
5. Implementar BFF i accions de rol, invitacions, autenticació/MFA, autorització de documents, auditoria d'accés, regles de flux i frontend definitiu.

Documentació tècnica consultada: https://supabase.com/docs/guides/database/postgres/row-level-security ; https://supabase.com/docs/guides/auth/auth-mfa ; https://supabase.com/docs/guides/storage/security/access-control .

## CI F1 (14-12-2026)

- `.github/workflows/security.yml`: proves de domini i RLS/Storage en un runner GitHub-hosted descartable; permisos contents:read; sense secrets del núvol ni desplegament.
- `scripts/test-security-ci.sh`: crea un projecte local temporal, genera la migració amb el CLI, aplica el SQL amb l'arrencada local, executa les proves per loopback amb ON_ERROR_STOP i neteja els contenidors.
- Les proves inclouen una política Storage permissiva sintètica per demostrar que les restriccions protegeixen els dos buckets i un JWT amb user_metadata manipulat. Tot es reverteix.
- CLI 2.122.1 fixat com a baseline de CI (no implica última versió); dependències transitives i imatges Docker no totalment fixades encara. Verificar el primer run, advisors i tests REST/Auth reals abans de tancar F1.
- No existeix un projecte remot TouristicTax identificat a la llista accessible. Cal escollir organització i autoritzar eventual cost abans de crear-lo. No reutilitzar cap projecte dental o de tercers.
