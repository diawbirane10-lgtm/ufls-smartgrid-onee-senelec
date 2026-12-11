# UFLS V2.1 — Self-Adaptive Digital Frequency Control & Industrial Load Shedding

**Cahier des charges technique et plan de développement**  
Auteur du projet : Birane Diaw — EMSI Rabat, GESI 4e année  
Date : 11 décembre 2026 | Révision : 0.1 | Statut : spécification initiale, à valider expérimentalement  
Branche : ufls-v2.1 | Référence V1 : branche main  
Plateforme cible : MATLAB/Simulink R2024a + TIA Portal V20 + S7-PLCSIM Advanced V7.0 + WinCC.

> Projet académique de mise en application et de progression en ingénierie. Les cas ONEE et SENELEC sont des modèles de démonstration, non des répliques certifiées ni des données officielles d'opérateurs. Aucune connexion à un réseau électrique réel n'est autorisée dans ce périmètre. Aucun résultat V2.1 n'est encore acquis.

## 1. Mission, périmètre et objectifs pédagogiques

Transformer le relais UFLS V1, développé lors de l'apprentissage initial de l'automatisme, en un système distribué de régulation fréquentielle numérique, estimation d'état, adaptation des gains, délestage et restauration. Le projet doit montrer l'évolution des compétences, pas revendiquer une invention scientifique.

- Représentation d'état : modélisation, linéarisation, commandabilité, observabilité, discrétisation, observateur de Luenberger et estimation des perturbations.
- Régulation industrielle : identification, régulation PI numérique, retour d'état LQR/LQI, adaptation, saturations, anti-windup, analyse de stabilité et comparaisons équitables.
- Automatique avancée : H∞ et μ-synthèse à étudier sur un modèle d'incertitude justifié ; MPC en extension si sa valeur est démontrée. Ne pas empiler des correcteurs dans la même boucle.
- Automatisme : blocs SCL, LAD, DB, interruptions cycliques, temporisations, machines à états et diagnostic.
- RLI : adressage IPv4, topologie, liaison S7 PUT/GET, cohérence des données, délais, watchdog, gestion des défauts ; configuration PROFINET IO/ET 200SP et étude PROFIBUS DP sans prétendre simuler les bus physiques.
- Supervision : WinCC, synoptique unifilaire, alarmes, tendances, états, modes et traçabilité.
- Validation : modèle de référence MATLAB, essais SIL avec code PLC réellement exécuté et co-simulation en boucle fermée.

**Périmètre obligatoire V2.1** : deux cas de réseau, un régulateur numérique à gains fixes puis à gains programmés sur une grandeur disponible, observateur, UFLS conventionnel indépendant logiquement, deux CPU virtuelles, communication OPC UA et S7, supervision, essais reproductibles. Le caractère auto-ajustable par identification en ligne est une extension conditionnée par l'identifiabilité ; si celle-ci échoue, documenter l'échec et conserver le gain scheduling. H∞ et μ-synthèse : comparaison MATLAB si les licences et modèles le permettent, portage PLC uniquement si utile et vérifié. Aucun HIL physique requis. Pas d'IA/LLM nécessaire.

La première étape de développement teste les interfaces ; elle fait partie de la V2.1 et ne constitue pas une V2.0 séparée.

## 2. Référence V1 à préserver

Sources internes : [README](../README.md), [fiche initiale](../fiche_technique_ufls_smartgrid.md), [dynamique](../modules/grid_dynamics.m), [automate](../modules/ufls_automaton.m), [cas ONEE](../params/params_ONEE.m), [cas SENELEC](../params/params_SENELEC.m), [simulation](../main_simulation.m), [validation](../results/validation/validation_report.csv).

| Paramètre V1 | ONEE (démo) | SENELEC (démo) |
|---|---:|---:|
| Fréquence nominale (Hz) | 50 | 50 |
| Base de puissance (MW) | 11000 | 1400 |
| Charge initiale (MW) | 6500 | 700 |
| H (s) | 5 | 3 |
| D (p.u./p.u.) | 1.5 | 1 |
| R (p.u./p.u.) | 0.05 | 0.05 |
| Tg (s) | 6 | 4 |
| Réserve P_gov_max (p.u. base) | 0.15 | 0.12 |
| Gain AGC historique | 0.08 | 0.08 |
| Perte de production (MW) à t=10 s | 1540 | 168 |
| Perte rapportée à S_base | 0.14 | 0.12 |
| Seuil alerte (Hz) | 49.5 | 49.5 |
| Seuils paliers (Hz) | 49 / 48.7 / 48.4 | 49 / 48.6 / 48.2 |
| Fractions cumulées de P_load0 | 10 / 15 / 20 % | 12 / 18 / 25 % |
| Confirmation (s) | 0.30 | 0.25 |
| Seuil restauration (Hz) | 49.90 | 49.90 |
| Maintien restauration (s) | 5 | 6 |
| Limite d'effondrement du modèle (Hz) | 47.5 | 47 |
| Pas Euler V1 (s) | 0.02 | 0.02 |
| Durée (s) | 200 | 200 |

Résultats archivés (non réexécutés dans cette révision) :

| Cas | Nadir | t nadir | Délestage maximal | Délestage final |
|---|---:|---:|---:|---:|
| ONEE | 48.956 Hz | 12.38 s | 10 % = 650 MW | 0 % |
| SENELEC | 48.983 Hz | 11.78 s | 12 % = 84 MW | 0 % |

Les 12 contrôles archivés correspondent à six assertions sur chacun des deux cas, pas à douze perturbations distinctes. Les états V1 sont NORMAL, ALERT, SHED1, SHED2, SHED3 et RESTORE. La fiche V1 rapporte un écart max MATLAB/Stateflow de 0.006 Hz sur 200 s ; résultat à reproduire avant toute conclusion V2.1. La logique RESTORE V1 n'augmente pas le niveau de délestage en cas de rechute : cette limite doit être corrigée explicitement dans V2.1, après essai de parité. Préserver tous les fichiers V1 et leurs résultats.

## 3. Architecture système et allocation des fonctions

~~~mermaid
flowchart TD
    G["Simulink : réseau, gouverneur, réserves, charges, capteurs"]
    A["PLC 1 S7-1500 : observateur, PI/LQI, adaptation"]
    B["PLC 2 S7-1500 : UFLS, restauration, interverrouillages"]
    IO["E/S et disjoncteurs émulés dans Simulink"]
    H["WinCC : supervision et alarmes"]
    G -->|"OPC UA : fréquence, puissance, disponibilité"| A
    A -->|"OPC UA : consigne numérique"| G
    G -->|"OPC UA : fréquence indépendante, retours départs"| B
    A <-->|"S7 PUT/GET : réserves, états, diagnostics"| B
    B -->|"OPC UA : demande ouverture / fermeture"| IO
    IO -->|"Puissance réellement déconnectée"| G
    A <-->|"Tags HMI"| H
    B <-->|"Tags HMI"| H
~~~

TIA Portal est l'environnement d'ingénierie ; les CPU virtuelles PLCSIM Advanced exécutent le code. MATLAB sert à synthétiser les gains et à analyser les données, Simulink représente le procédé. En mode SIL, les décisions effectives sont calculées dans le PLC, jamais dans un bloc MATLAB déguisé en contrôleur Siemens. Un Stateflow de référence reste disponible en variante séparée pour comparaison, pas comme deuxième actionneur concurrent.

| Élément | Fonction / limite |
|---|---|
| PLC 1, S7-1511-1 PN candidat | Commande de puissance, observateur, adaptation, diagnostic |
| PLC 2, S7-1511-1 PN candidat | Protection et restauration, exécution ordres départs |
| ET 200SP IM 155-6 PN candidat | Configuration matérielle cible ; E/S émulées pendant SIL |
| WinCC (édition selon licence V20) | Supervision, pas de protection dans l'HMI |
| Simulink | Réseau agrégé, dynamique actionneur, capteurs, disjoncteurs, perturbations |
| PLCSIM Advanced | Exécution virtuelle CPU ; pas de simulation native des bus PROFINET IO/PROFIBUS DP |

Le choix exact de référence CPU et firmware dépend du catalogue et de la matrice de compatibilité installés. Le découplage des CPU ne constitue pas une redondance de sûreté certifiée : elles partagent le même ordinateur et la même source simulée. La protection de secours V2.1 est indépendante **logiquement** de l'estimation et de la communication S7. Pour une installation réelle, relais dédiés, coordination, analyse de risques et validation séparée seraient nécessaires.

## 4. Modèle physique et représentation d'état

### 4.1 Unités et conventions

Utiliser les grandeurs incrémentales en p.u. sur une base de puissance commune S_base. x_f=(f-f0)/f0 ; x_m=ΔP_m/S_base ; d=P_loss/S_base positif pour une perte de production ; s=P_shed_actual/S_base positif pour une réduction de charge ; u=correction de consigne de production en p.u. Le statisme R reste dans le gouverneur primaire. Le PLC remplace l'AGC secondaire historique, sans supprimer accidentellement le statisme ni doubler l'intégrateur AGC.

### 4.2 Modèle initial de synthèse, avant saturation

$$
\dot{x}_f = \frac{x_m-d+s-Dx_f}{2H},\qquad
\dot{x}_m = \frac{-x_m-x_f/R+u}{T_g}.
$$

$$
x=\begin{bmatrix}x_f\\x_m\end{bmatrix},\quad
A=\begin{bmatrix}-D/(2H)&1/(2H)\\-1/(RT_g)&-1/T_g\end{bmatrix},\quad
B=\begin{bmatrix}0\\1/T_g\end{bmatrix},\quad
E=\begin{bmatrix}-1/(2H)\\0\end{bmatrix}.
$$

$$
\dot x=Ax+Bu+E(d-s),\qquad y=Cx,\qquad C=\begin{bmatrix}1&0\end{bmatrix}.
$$

Ce modèle est directement dérivé de la V1 sans le troisième état AGC, désormais externalisé. Le troisième état éventuel d'une turbine ou d'un servomoteur ne sera ajouté qu'avec une dynamique justifiée ; ne pas introduire un état de gouverneur fictif uniquement pour augmenter l'ordre.

Pour H, Tg positifs et finis, la matrice de commandabilité [B AB] a un déterminant non nul (-1/(2H Tg²)) et la matrice d'observabilité [C; CA] a pour déterminant 1/(2H). Ce résultat ne garantit ni bonne condition numérique, ni identification simultanée de tous les paramètres, ni commandabilité globale en présence de saturations.

### 4.3 Ordres de grandeur

Au début du défaut, sans réponse mécanique ni délestage, RoCoF = -f0*d/(2H) : ONEE -0.70 Hz/s ; SENELEC -1.00 Hz/s. Une latence supplémentaire de 100 ms représente localement environ 0.07 et 0.10 Hz de chute supplémentaire, avant modification de la dynamique. La réserve V1 vaut 1650 MW et 168 MW ; le cas SENELEC nominal est exactement à la limite de réserve face à une perte de 168 MW. La restauration à 50 Hz sans délestage n'est donc pas garantie si les réserves diminuent.

### 4.4 Procédé non linéaire

Saturation historique x_m dans [0,P_gov_max] pour la parité ; extension signée seulement avec modèle de marge descendante défini. Introduire les limites de consigne, vitesse de variation, disponibilité des réserves, délais d'ouverture/fermeture, erreurs capteurs et perturbations. Calculer s à partir des retours réels simulés et non des ordres envoyés.

Discrétiser le modèle par maintien d'ordre zéro (c2d, ZOH) pour la synthèse. Utiliser Euler V1 uniquement pour la régression historique ; vérifier la convergence de la simulation en divisant le pas par deux. Vérifier les dimensions, signes, unités, rangs et valeurs propres aux différents points de fonctionnement.

## 5. Régulateur numérique auto-adaptatif

### 5.1 Observateur

Pour une période Ts et une perturbation nette w=d-s mesurée ou estimée :

$$
\hat x_{k+1}=A_d\hat x_k+B_du_{applied,k}+E_d\hat w_k+L_d(y_k-C\hat x_k).
$$

Employer la commande effectivement appliquée après saturation et la bonne convention de temps. Calculer L_d par placement de pôles sur le système dual (place(Ad',C',poles)'), vérifier la stabilité de Ad-Ld*C. Initialiser xhat à l'équilibre ; gérer données invalides, écart d'innovation, saturation et redémarrage. Comparer les états estimés aux états vrais uniquement dans les logs Simulink, jamais comme accès caché du contrôleur.

Si d inconnu, tester un état perturbation quasi constant (d[k+1]=d[k]) dans un modèle augmenté avec s connu. Recalculer l'observabilité et la sensibilité au bruit. Ne pas supposer que H et d peuvent être identifiés conjointement avec la seule fréquence ; mesurer x_m ou disposer d'une information indépendante sur la perturbation/production si nécessaire. Kalman constitue une comparaison optionnelle, avec covariances motivées.

### 5.2 Correcteurs à comparer

- C0 : gouverneur et AGC V1, puis PI numérique comme référence industrielle, anti-windup et mêmes contraintes d'actionneur.
- C1 : LQR discret à gains constants, coût quadratique en états/commande.
- C2 : LQI fixe avec action intégrale, conçu sur le modèle augmenté.
- C3 : LQI à gains programmés, contrôleur principal V2.1 ; estimation ou mesure admissible du paramètre de scheduling.
- C4 : STR par identification récursive en ligne et mise à jour bornée des gains, extension si identifiabilité et stabilité suffisantes.
- C5 : H∞ robuste ; pondérations fréquence, effort de commande, incertitudes et bruit justifiées.
- C6 : μ-synthèse si incertitudes structurées multiples pertinentes et Robust Control Toolbox disponible ; vérifier le bénéfice par rapport à C5.
- C7 : MPC en option pour contraintes explicites, si temps de calcul et avantages justifient l'effort.

Chaque méthode utilise la même information disponible, la même dynamique de gouverneur, les mêmes limites, scénarios et périodes de mise à jour pour la comparaison principale. Une méthode peut perdre : les résultats négatifs sont conservés. LQR seul ne garantit pas le rejet statique d'une perturbation constante.

### 5.3 LQI discret

Définir xi comme intégrale de l'erreur r-y, r=0 en p.u. incrémental.

$$
\xi_{k+1}=\xi_k+T_s(r_k-y_k),\qquad
u_{raw,k}=-K_x\hat x_k-K_i\xi_k.
$$

Le signe numérique de Ki est donné par la synthèse, pas imposé a priori. Calculer le gain augmenté avec dlqr sur [Ad 0; -Ts*C 1], [Bd; 0], poids Q>=0, R_u>0, vérifier la stabilisabilité et les pôles. Normaliser les grandeurs et documenter les poids. Appliquer saturation et rampe, puis anti-windup par gel conditionnel de l'intégration ou retour de saturation correctement signé ; vérifier la reprise sans à-coup.

### 5.4 Adaptation — stratégie retenue

Gain scheduling hors ligne sur H et éventuellement un deuxième paramètre si identifiable. Première grille de conception proposée H=2,3,4,5,6 s, à confirmer par tests ; elle ne représente pas des valeurs officielles d'opérateurs. Générer une banque (Ad,Bd,Ed,Ld,Kx,Ki) et versionner les coefficients. En première étape, sélectionner les gains selon une mesure externe de configuration explicitement étiquetée ; dans l'étape suivante, remplacer par une estimation indépendante valide.

- L'adaptation ne doit pas changer la consigne physique instantanément : gestion bumpless, hystérésis, limitation de vitesse et temps de résidence à déterminer.
- Ne pas extrapoler hors domaine ; repli sur gain fixe prévalidé, alarme et blocage adaptation.
- Interpolation seulement si la stabilité de la famille/interpolation est étudiée. La stabilité des points gelés ne suffit pas à garantir celle d'un système commuté.
- Chercher une fonction de Lyapunov commune si faisable ; sinon vérifier conditions de commutation et annoncer la portée limitée des essais.
- Mise à jour initiale de scheduling 1 s, valeur de départ à tester. Ne pas refaire une synthèse de Riccati ou D-K itération à chaque cycle PLC.
- STR optionnel : RLS sur régression identifiée, projection des paramètres, facteur d'oubli documenté, excitation persistante et seuil de confiance ; gel lors des saturations ou mesures incohérentes. Pas d'injection de perturbation sur réseau réel. Une identification non concluante ne sera pas dissimulée derrière un accès à H vrai dans Simulink.

### 5.5 Exécution en SCL

Les matrices et gains sont produits par scripts MATLAB R2024a, exportés avec ordre des coefficients, version, période, unités et checksum. Les FB SCL exécutent les récurrences (LREAL interne si supporté, REAL d'interface si nécessaire), sans dépendance au processus MATLAB pour le calcul de commande. Test unitaire sur vecteurs de référence et comparaison de précision float32/float64. Vérifier le temps de calcul PLC pour chaque version. Les gains invalides ou non finis sont rejetés ; dernier jeu de gains validé conservé.

## 6. Protection UFLS et restauration

La protection n'attend pas que la régulation échoue pour armer ses seuils : elle surveille en permanence, directement depuis ses mesures indépendantes simulées. Elle déclenche selon les paramètres historiques pour la référence, sans veto du PLC 1. L'estimation de réserve et le RoCoF peuvent fournir une couche d'anticipation optionnelle, jamais annuler la protection de secours.

Les paliers V1 sont cumulatifs. Les groupes incrémentaux valent ONEE 650/325/325 MW et SENELEC 84/42/49 MW ; le reste constitue un groupe non délestable dans cette démonstration, pas une classification réelle de charges critiques.

États : NORMAL, ALERT, SHED1, SHED2, SHED3, RESTORE, avec mode dégradé et diagnostic de défaut orthogonaux à l'état opérationnel. Une confirmation doit être continue et se réinitialiser dès disparition du critère. Un étage supplémentaire peut être demandé si la fréquence continue à chuter. En RESTORE, toute nouvelle sous-fréquence pertinente bloque la restauration et autorise une réescalade selon règles validées.

Délestage adaptatif optionnel : sélectionner des groupes admissibles à partir d'un déficit net estimé et de la réserve réellement accessible, en respectant priorités, limites et délais. Ne pas confondre déficit estimé et puissance optimale à délester. Comparer au conventionnel sur le même régulateur, afin d'isoler l'effet de la protection de celui de la régulation.

Restauration : stabilité de fréquence durant le maintien, données fraîches, réserve suffisante, absence de défaut, retour disjoncteur cohérent, un groupe à la fois, délai de stabilisation, interruption si nouvelle chute. Prévoir acquittement et échec d'exécution. Ne pas commander ouverture et fermeture simultanément. La restauration à 100 % est une cible conditionnelle, pas une obligation si l'équilibre physique est impossible.

## 7. Réseaux locaux industriels — protocoles et interfaces

### 7.1 Décisions de protocole

| Liaison | Choix | Rôle | Limite / repli |
|---|---|---|---|
| Simulink ↔ chaque PLC | OPC UA, Simulink client, CPU serveur | Mesures et ordres bidirectionnels | Non déterministe ; API Siemens si synchronisation insuffisante |
| PLC1 ↔ PLC2 | S7 PUT/GET sur Industrial Ethernet/TCP-IP | Réserves, état, acquittements, diagnostic | DB de transfert non optimisés ; TCP TSEND_C/TRCV_C si indisponible |
| PLC ↔ WinCC | Connexion S7 HMI selon édition | Tags, commandes de test autorisées | Ne jamais bloquer les protections sur la supervision |
| PLC2 ↔ ET 200SP | PROFINET IO cible | E/S déportées | Configurable mais bus non simulé par PLCSIM Advanced V7 ; map E/S virtuel |
| PROFIBUS DP | Étude RLI comparative | RS-485, maître/esclave, GSD, cycle, diagnostic | Pas de simulation de trames DP ; hors chemin SIL |

OPC UA et S7 ne sont pas synonymes de PROFINET IO. L'expérience SIL mesure les échanges applicatifs et non la performance du bus de terrain. Aucun IEC 61850/GOOSE réel n'est revendiqué ; étude documentaire éventuelle pour protection électrique.

### 7.2 Plan réseau de laboratoire proposé (à ajuster selon conflits locaux)

| Noeud | IP | Masque | Service |
|---|---|---|---|
| Windows / adaptateur virtuel Siemens | 192.168.100.1 | 255.255.255.0 | Client MATLAB |
| PLC1 UFLS_Regulator | 192.168.100.10 | idem | OPC UA 4840 par défaut, S7 |
| PLC2 UFLS_Protection | 192.168.100.20 | idem | OPC UA 4840 par défaut, S7 |
| ET 200SP cible | 192.168.100.30 | idem | PROFINET IO physique futur |
| WinCC Runtime sur PC | IP hôte selon configuration | idem | HMI |

Utiliser un sous-réseau isolé, sans routage vers le campus ou Internet. Pas de désactivation générale du pare-feu ; règles ciblées uniquement. Ne pas commiter mots de passe, certificats privés, secrets ni licences. Activer authentification et politiques de sécurité OPC UA compatibles, faire confiance aux certificats explicitement. Pour PUT/GET, limiter l'accès au seul laboratoire et à des DB dédiés, désactiver lorsque non utilisé ; ce mécanisme ne fournit pas la sûreté d'une protection certifiée.

### 7.3 Démarrage OPC UA (gate G1)

1. Vérifier TIA V20, STEP 7 Professional, firmware CPU, PLCSIM Advanced V7.x et licences locales. Dans MATLAB : ver, which opcua, which readValue, which writeValue. Vérifier Control System Toolbox, Industrial Communication Toolbox et, en option, System Identification/Robust Control/MPC Toolboxes. Ne pas supposer leur activation.
2. Créer projet UFLS_V21, CPU S7-1500 compatible ; activer support simulation lors de compilation si requis.
3. Démarrer PLCSIM Advanced avec TCP/IP Single Adapter, adaptateur Ethernet virtuel Siemens, pas Softbus seul. Configurer IP, compiler et télécharger dans la CPU virtuelle.
4. Activer OPC UA Server dans propriétés CPU et accès aux variables d'interface. Configurer licence Runtime, endpoints, droits et certificats. Mettre CPU en RUN.
5. Tester port local par PowerShell : Test-NetConnection 192.168.100.10 -Port 4840. L'absence de ping ne suffit pas à conclure à l'échec OPC UA.
6. Tester client MATLAB : découvrir serveurs/nœuds, authentifier puis connecter. Ne pas inventer NodeId ou index namespace. Utiliser la syntaxe des fonctions réellement installées R2024a.
7. Écrire Test_Input, laisser PLC calculer Test_Output=2*Test_Input, relire avec numéro de séquence acquitté. Tester valeurs négatives, positives, zéro et limites représentables ; 100 échanges consécutifs sans erreur est le premier critère provisoire.
8. Tester reconnexion et valeurs périmées avant de connecter le procédé. Puis ajouter OPC UA Read/Write dans Simulink R2024a et faire un test boucle fermée sur modèle simple.
9. Refaire avec PLC2, mesurer simultanément. Archiver versions, captures, logs et configuration sans secrets.

### 7.4 Contrat de données OPC UA

Deux DB par CPU, sens d'écriture unique. Types IEC : BOOL, UDINT, UINT, REAL ; nommage symbolique. Valeurs p.u. sauf suffixe explicite. Pas de valeurs implicites en MW. Toutes les mesures et commandes portent SampleSeq, SessionId, Valid et temps simulé. Horodatage réception local séparé ; ne pas soustraire des horloges non synchronisées.

| DB / variable | Type | Sens | Signification |
|---|---|---|---|
| DB_PlantToReg.Frequency_Hz | REAL | Plant→PLC1 | fréquence mesurée |
| DB_PlantToReg.Pm_pu | REAL | Plant→PLC1 | mesure optionnelle de puissance mécanique/équivalent |
| DB_PlantToReg.PmValid | BOOL | Plant→PLC1 | disponibilité mesure optionnelle |
| DB_PlantToReg.Reserve_pu | REAL | Plant→PLC1 | réserve réellement disponible |
| DB_PlantToReg.ShedActual_pu | REAL | Plant→PLC1 | puissance effectivement délestée |
| DB_PlantToReg.UApplied_pu | REAL | Plant→PLC1 | consigne effectivement appliquée |
| DB_PlantToReg.HConfig_s | REAL | Plant→PLC1 | métadonnée de scheduling seulement en mode test documenté |
| DB_PlantToReg.SampleSeq / SessionId | UDINT | Plant→PLC1 | identité échantillon / exécution |
| DB_PlantToReg.SimTime_s | LREAL | Plant→PLC1 | temps du modèle |
| DB_PlantToReg.Valid | BOOL | Plant→PLC1 | validité globale |
| DB_RegToPlant.UCmd_pu | REAL | PLC1→Plant | correction numérique de production |
| DB_RegToPlant.AckSeq / SessionId | UDINT | PLC1→Plant | association avec échantillon traité |
| DB_RegToPlant.CommandValid | BOOL | PLC1→Plant | autorisation d'utilisation en simulation |
| DB_RegToPlant.ControllerMode | UINT | PLC1→Plant | PI, LQI, scheduling, fallback |
| DB_RegToPlant.GainSetID | UINT | PLC1→Plant | jeu de gains utilisé |
| DB_RegToPlant.XHat_f_pu / XHat_m_pu | REAL | PLC1→Plant | états estimés pour logging |
| DB_RegToPlant.Dhat_pu / Hhat_s | REAL | PLC1→Plant | estimations si validées, sinon invalides |
| DB_RegToPlant.EstimatorValid | BOOL | PLC1→Plant | qualité estimation |
| DB_PlantToProt.Frequency_Hz | REAL | Plant→PLC2 | mesure distincte du régulateur |
| DB_PlantToProt.BreakerClosedMask | UDINT | Plant→PLC2 | retours des groupes |
| DB_PlantToProt.BreakerAvailableMask | UDINT | Plant→PLC2 | disponibilité |
| DB_PlantToProt.ShedActual_pu | REAL | Plant→PLC2 | retour puissance délestée |
| DB_PlantToProt.SampleSeq / SessionId | UDINT | Plant→PLC2 | séquence / exécution |
| DB_PlantToProt.SimTime_s | LREAL | Plant→PLC2 | temps modèle |
| DB_PlantToProt.Valid | BOOL | Plant→PLC2 | validité |
| DB_ProtToPlant.DesiredOpenMask | UDINT | PLC2→Plant | état demandé, idempotent |
| DB_ProtToPlant.CommandSeq / AckSeq / SessionId | UDINT | PLC2→Plant | corrélation |
| DB_ProtToPlant.State / AlarmCode | UINT | PLC2→Plant | état et défaut |
| DB_ProtToPlant.CommandValid | BOOL | PLC2→Plant | validité commande |

Bits 0..2 = groupes 1..3, bit 3 = groupe non délestable (jamais demandé ouvert). Masques non reconnus rejetés. Affecter les tags d'écriture OPC UA uniquement au producteur désigné.

Cohérence : une écriture multi-nœuds OPC UA n'est pas nécessairement atomique. Utiliser double-buffer ou handshake : producteur écrit payload inactif, puis publie séquence de commit ; consommateur prend un snapshot stable (vérification version avant/après, ou deux lectures cohérentes), traite chaque séquence une fois et acquitte. Le producteur ne réécrit pas le buffer en cours de consommation. Définir comportement overflow UDINT, doublons, paquets hors ordre et changement SessionId. Ne pas mettre à jour l'observateur 10 fois avec une seule mesure sans modèle de prédiction explicite. En cas de perte, geler l'adaptation, signaler le défaut et appliquer repli documenté.

### 7.5 Communication S7 PUT/GET

Configurer liaison S7 entre CPU, autorisation partenaire et DB standard non optimisés dédiés à l'accès distant. Ne pas exposer les DB internes. Utiliser un seul propriétaire par zone, copies entre DB de communication et blocs applicatifs. Exécuter les instructions asynchrones avec front REQ, BUSY/DONE/NDR/ERROR/STATUS selon l'instruction, sans relancer tant que transaction active. Vérifier signatures dans STEP 7 V20. Utiliser séquences, watchdog, validation des longueurs et cohérence du snapshot.

Proposition de mapping fixe à confirmer dans les offsets compilés : en-tête de 4 UDINT (version, session, seq, ack) à offsets 0/4/8/12, payload à partir de 16, REAL 4 octets. DB_RegTx : réserve, estimation déficit, état régulation, qualité et heartbeat ; DB_ProtTx : état, masques demandé/réel, puissance délestée, alarme et heartbeat. Champs BOOL/UINT à aligner explicitement ou packer en UDINT ; publier un fichier d'offsets après compilation. Pas de lecture/écriture arbitraire de mémoire.

Essais : deux CPU RUN ; PUT d'une zone de test, GET du retour, vérifier données à la source et à la destination ; STOP d'une CPU, perte liaison, rétablissement et changement de session. La perte S7 ne doit jamais inhiber l'UFLS local lorsque ses propres mesures sont valides.

### 7.6 Plans de repli de co-simulation

A. OPC UA natif : premier choix, faible complexité. Si licence Industrial Communication Toolbox manque, passerelle Python asyncua sur le même serveur, interface locale MATLAB/Simulink ; conserver le contrat de données. Cela ne répare pas un serveur OPC UA absent.
B. API native PLCSIM Advanced : si échange OPC UA non fiable ou synchronisation insuffisante, prototype C#/C++ ou interface MATLAB compatible DLL, lecture/écriture d'E/S ou tags supportés, avancement par points de synchronisation. Vérifier SDK V7, architecture 64 bits, ABI, licences, compatibilité des exemples historiques ; ne pas réutiliser MEX/S-function non vérifié.
C. TCP applicatif direct : TSEND_C/TRCV_C côté S7, client MATLAB tcpclient si disponible ou Python. Définir format binaire versionné, longueur, ordre des octets, framing, séquences et timeouts. Alternative Modbus TCP si blocs et bibliothèques installés compatibles ; mapper registres et endianess.
D. Si aucun chemin live ne fonctionne : replay hors ligne de signaux CSV et tests PLC indépendants, résultats marqués open-loop ; **ne pas déclarer la V2.1 en boucle fermée achevée**. Ne pas remplacer la co-simulation par une simulation 100 % TIA sans décision explicite.

## 8. Temps, ordonnancement et synchronisation

| Paramètre | Valeur initiale proposée | Justification / statut |
|---|---:|---|
| Pas procédé Simulink | 1 ms | convergence à vérifier, garder 20 ms pour régression V1 |
| Cycle OB contrôle et surveillance | 10 ms | mesurer exécution et surcharge |
| Échange OPC UA nominal | 50 ms | test initial ; commencer à 100 ms si nécessaire |
| Période régulateur/observateur Ts | 50 ms | traiter une mesure fraîche par période ; recalcul gains si modifié |
| Échange S7 | 100 ms | données coordination non critiques |
| Mise à jour scheduling | 1 s | démarrage prudent |
| HMI | 250–1000 ms | sans influence sur protection |
| Watchdog mesures / S7 | 3 périodes nominales | hypothèse à ajuster aux mesures |
| Durée cas V1 | 200 s | comparaison historique |

Le cycle OB10ms est distinct du pas de commande 50ms : timers UFLS utilisent une base temporelle définie et les mesures sont actualisées au rythme de l'interface. Ne pas utiliser Ts=10ms dans un observateur mis à jour toutes les 50ms. Choisir traitement de mesure par séquence et tenir les dernières commandes par ZOH. Si une séquence manque, enregistrer l'écart et ne pas compresser artificiellement le temps.

OPC UA en mode simulation pacing 1x permet une première co-simulation asynchrone, non temps réel dur. Mesurer temps mur, temps Simulink, temps PLC, délai acquisition→ordre→retour, RTT, gigue et pertes. RTT/2 n'est pas une mesure garantie du délai aller. Enregistrer p50/p95/p99/max, nombre d'échantillons, charge CPU et versions.

Budget provisoire : viser p95 acquisition→ordre <=100 ms (hors confirmation UFLS et délai disjoncteur), aucun échantillon périmé appliqué, aucune erreur non traitée ; ajuster après première campagne. Pour juger le retard acceptable, utiliser marge fréquentielle m_f et borne RoCoF r_max : tau_max <= m_f/r_max après déduction des temporisations et délais d'actionnement. Le seuil ne constitue pas une spécification de sécurité réseau réelle.

Si OPC UA ne permet pas la fidélité de temps, passer à API synchronisée : écrire entrées à t_k, avancer PLC jusqu'au point convenu, lire sorties, intégrer procédé au pas suivant, enregistrer ordre et timebase. Confirmer la sémantique exacte des points de synchronisation V7 ; ne pas confondre un cycle PLC et une durée physique arbitraire.

## 9. Organisation du logiciel

Arborescence cible (nouveaux fichiers à créer progressivement ; seul ce document est livré dans cette révision) :

~~~text
docs/
  UFLS_V2.1_CAHIER_DES_CHARGES.md
  interfaces/
  validation/
v2_1/
  matlab/
    params/
    models/
    design/
    export/
    tests/
  simulink/
    plant/
    reference/
    cosim/
  tia/
    plc1/
    plc2/
    types/
    hmi/
    exports/
  bridge/
  tests/
  results/
~~~

PLC1 : OB1 diagnostic et orchestration ; OB cyclique configurable (ex. OB30) ; FB_MeasurementValidation, FB_Observer, FB_PI, FB_LQI, FB_GainScheduler, FB_Identification (option), FB_CommandLimiter, FB_S7Exchange, FB_Watchdog ; DB_Parameters, DB_Observer, DB_Gains, DB_Interface.
PLC2 : FB_FrequencyMonitor, FB_UFLS, FB_Restore, FB_FeederControl, FB_Interlocks, FB_BreakerFeedback, FB_S7Exchange, FB_AlarmManager ; DB_ProtectionParams et DB_Interface.
SCL pour calcul numérique, FB et machines à états ; LAD pour interverrouillage et fonctions booléennes lisibles. GRAPH optionnel, pas nécessaire. Utiliser sources exportées et projet TIA archivé compatible V20, ne pas commiter caches lourds. WinCC Runtime selon licence.

## 10. Supervision WinCC

Pages obligatoires : vue d'ensemble et synoptique unifilaire ; fréquence et RoCoF ; régulation (consigne, puissance, états estimés, gain actif, réserve, saturation) ; UFLS (paliers, commandes/retours, restauration, défauts) ; réseau (état CPU, qualité, séquences, watchdog) ; journal alarmes/événements et tendances.

Modes : SIMULATION, AUTO, FIXED_GAIN, ADAPTIVE, FALLBACK et arrêt d'essai. L'HMI est opérateur de test uniquement. Commandes manuelles soumises à validation et acquittement ; ne pas écrire directement les sorties de protection. Les changements de gains ou paramètres sont versionnés, validés et permis dans des états explicitement autorisés. Les perturbations sont injectées dans Simulink. Afficher l'unité et la qualité de chaque valeur, distinguer consigne et retour réel ; les défauts de communication restent visibles.

## 11. Exigences traçables et critères d'acceptation

Toutes les valeurs non issues de V1 ci-dessous sont des cibles initiales, révisables avec justification et avant la campagne finale. Pas de résultat présenté comme mesuré sans preuve.

| ID | Exigence | Vérification / preuve attendue |
|---|---|---|
| REF-01 | Préserver V1 et reproduire ses résultats | scripts run_all/validate_project, CSV et commit |
| MOD-01 | Modèle d'état avec conventions p.u. | dérivation, test équilibre, comparaison dérivées V1 |
| MOD-02 | Vérifier rangs, condition numérique, convergence | script MATLAB, matrices et rapport |
| OBS-01 | Estimation d'état sans accès aux états vrais | code, logs d'erreur RMSE, biais et convergence |
| OBS-02 | Mesures invalides et perturbation inconnue traitées | injection défaut, tests repli |
| REG-01 | PI/LQI discret exécuté dans PLC | export SCL, traces et vecteurs golden |
| REG-02 | Adaptation réelle des gains selon signal admissible | logs gain/paramètre, changement de régime et contrôle de repli |
| REG-03 | Saturation, rampe et anti-windup | scénarios réserve limitée, retour sans emballement |
| REG-04 | Pôles stables pour points de synthèse et commutations étudiées | calculs, analyse/interpolation, tests adverses |
| COM-01 | Échange OPC UA bidirectionnel sur 2 CPU | 100 échanges aller-retour par CPU puis essai endurance |
| COM-02 | Liaison S7 et cohérence du snapshot | trace PUT/GET, séquences, ERROR/STATUS |
| COM-03 | Détection timeout, redémarrage, données périmées | fautes injectées, preuve de non-application |
| TIM-01 | Mesurer délais et gigue, périodes cohérentes | CSV des horodatages, p50/p95/p99/max |
| TIM-02 | Absence d'overrun du cycle contrôle dans les essais | trace PLC ; cible temps d'exécution mesuré <50 % du budget cycle |
| PRO-01 | Aucun délestage nominal ni sur mesure invalide | scénario sans défaut, défaut capteur |
| PRO-02 | Déclenchement seuil/confirmation exacts | traces, tolérance liée à échantillonnage |
| PRO-03 | Protection continue pendant restauration et perte S7 | tests rechute et perte coordination |
| PRO-04 | Aucun ordre contradictoire ni ouverture groupe non délestable | assertions sur masques |
| PRO-05 | Retours disjoncteurs et délais pris en compte | test de refus d'ouverture / fermeture |
| HMI-01 | Synoptique, alarmes, historiques, qualités | démonstration et captures |
| VAL-01 | Co-simulation réellement fermée | preuve fréquence→PLC→ordre→charge→fréquence |
| VAL-02 | Comparaison équitable des correcteurs | scénarios et paramètres communs, logs |
| VAL-03 | Résultats reproductibles | versions, seeds, config, scripts, commit, CSV |
| SAF-01 | Aucun accès à installation réelle ni secret commité | revue configuration et dépôt |

Régression nominale avant amélioration : reproduire au pas 20ms la V1 avec même algorithme, puis quantifier séparément les écarts dus à la discrétisation, délais, restauration modifiée et régulateur. En parité synchronisée viser écart nadir <=0.02 Hz et temps d'événement <=1 pas d'échange supplémentaire par transition, cibles de départ ; si échec, expliquer la cause avant de modifier la référence. Ne pas exiger ces écarts du mode asynchrone sans budget de délai.

Critères régulation : absence de divergence et dépassement des bornes physiques, maintien de la limite d'effondrement **du modèle** (47.5/47 Hz) sur les scénarios déclarés faisables ; comparer aussi fréquence de service, durée sous seuils, erreur intégrale, temps de retour dans bande ±0.1 Hz, effort et variation de commande, énergie non desservie. Pour une comparaison de scheduling, viser amélioration d'au moins un indicateur sans régression de sûreté ; aucune amélioration chiffrée présumée. Tout cas infaisable par manque de réserve est déclaré tel.

## 12. Plan de validation

Séparer essais de synthèse (MATLAB), essais fonctionnels PLC, essais intégrés SIL et limites du modèle. Réserver des scénarios non utilisés pour régler les gains. Paramètres de stress proposés (non représentatifs de statistiques opérateur).

| Test | Injection / condition | Vérification |
|---|---|---|
| T01 | 50 Hz, aucun défaut | pas d'ordre, équilibre |
| T02/T03 | pertes V1 ONEE et SENELEC | régression et résultats nouveaux |
| T04 | perte brève sous seuil temporel | pas de déclenchement intempestif |
| T05 | perturbation exactement au seuil puis de part et d'autre | convention et remise à zéro TON |
| T06 | perte plus forte, 0.05–0.20 p.u. selon faisabilité | progression paliers |
| T07 | changement H=2–6 s ou changement de régime | stabilité, adaptation, gain actif |
| T08 | D, Tg, R ±20 % individuellement et combinés | robustesse |
| T09 | réserve réduite, saturation et rampe | anti-windup, restauration conditionnelle |
| T10 | bruit f, ex. sigma=0.01 Hz ; biais ±0.02 Hz | qualité observateur et RoCoF |
| T11 | mesure bloquée, NaN/invalide, séquences dupliquées | diagnostic et repli |
| T12 | délais injectés 0/50/100/200 ms et gigue | budget temps et stabilité |
| T13 | perte temporaire OPC UA 0.2/1/5 s | données périmées rejetées |
| T14 | perte S7 ou STOP PLC1 | UFLS indépendant |
| T15 | redémarrage PLC2 | cohérence états et retours avant restauration |
| T16 | disjoncteur refuse ordre / délai accru | non-comptabilisation d'un délestage fictif |
| T17 | nouvelle perte durant restauration | arrêt et réescalade |
| T18 | gain absent, invalide, hors domaine | repli fixe, pas d'à-coup dangereux |
| T19 | indisponibilité d'un groupe et priorité | sélection admissible |
| T20 | endurance communications et HMI | gigue, erreurs, charge PC |
| T21 | balayage aléatoire à seed fixe, cas de test distincts | distributions et pires cas |

Pour T04/T05 tester avec injection de fréquence synthétique isolée afin d'obtenir exactement les transitions voulues ; les scénarios physiques sont séparés. Les défaillances de mesure ne garantissent pas la sûreté globale : un repli virtuel conserve les charges déjà délestées, bloque les restaurations et signale la perte de capacité de protection ; le comportement réel nécessite étude de sûreté. Tester sans délestage et avec protection identique pour isoler l'effet régulateur, puis mêmes régulateurs avec différentes protections.

Métriques : nadir Hz, RoCoF Hz/s (fenêtre et filtrage documentés), durée sous fréquence, temps de stabilisation, MW délestés, E_NS = somme(P_shed_MW*dt_s)/3600 en MWh, saturation et effort de commande, RMSE observateur en unités physiques, délai de décision, délai de retour, taux de restauration, déclenchements intempestifs et pertes réseau. Pour un essai infaisable, montrer pourquoi au lieu de l'exclure silencieusement.

Logs minimaux : scenario_id, seed, config_hash, controller_id, gain_id, sim_time_s, wall_time, sample_seq, f_true_Hz, f_meas_Hz, xhat, d_true_pu (log seulement), dhat, u_raw, u_cmd, u_applied, reserve, shed_requested, shed_actual, breaker_mask, state, quality, ack, latency, cycle_time, alarm. Conserver métadonnées et preuves séparées des scripts.

## 13. Roadmap d'exécution et gates

- [ ] G0 — Environnement : inventorier versions, toolboxes, licences, firmware et RAM ; cloner la branche ; lancer la référence V1 sans changement.
- [ ] G1 — Communication : CPU1 virtuelle, aller-retour OPC UA, mesures de latence ; aucune logique complexe avant ce test. En cas d'échec, diagnostiquer adaptateur, endpoint, certificats, tags et licences, puis passer au repli adapté.
- [ ] G2 — Modèle : dériver état, scripts de rangs, discrétiser, implémenter procédé avec entrées u et s ; comparer V1.
- [ ] G3 — Régulateurs MATLAB : PI, LQR, LQI ; observateur ; saturations ; essais sur deux cas ; export coefficients et vecteurs golden.
- [ ] G4 — Exécution PLC1 : FB SCL, OB cyclique, tests numériques, connexion Simulink, preuve boucle fermée et budget temps.
- [ ] G5 — PLC2 et UFLS : portage logique V1, tests de parité, correction RESTORE, disjoncteurs virtuels, S7 PUT/GET et watchdog.
- [ ] G6 — Adaptation : banque de gains, test signal de scheduling connu puis estimé, stabilité et repli ; STR si faisable.
- [ ] G7 — SCADA : WinCC, synoptique, alarmes, diagnostics, tendances.
- [ ] G8 — Validation comparative et robuste : campagne T01–T21, H∞/μ-synthèse selon intérêt, publication résultats et limitations.
- [ ] G9 — Livraison : scripts, exports SCL, projet TIA, modèles SLX, tableaux d'essais, rapport et démonstration.

**Session de démarrage du 11 décembre :** priorité G0/G1. Faire tourner une CPU et valider l'aller-retour avant de passer à deux CPU ; démarrer les scripts de synthèse G2 en parallèle uniquement après identification des contraintes d'interface. Ne pas considérer l'installation ni la connexion comme déjà réalisées.

Definition of Done : toutes exigences obligatoires ont un résultat PASS/FAIL/NOT RUN, une preuve et un responsable ; aucune case FAIL critique masquée ; V1 intacte ; V2.1 effectivement en boucle fermée ; adaptativité démontrée ou portée explicitement réduite ; aucun HIL ni performance industrielle revendiqués sans essais physiques.

## 14. Risques et prémortem

| Risque | Signal précoce | Réponse |
|---|---|---|
| Incompatibilité CPU/firmware ou licence | serveur absent, téléchargement échoue | vérifier matrice, version, licence avant développement |
| OPC UA connecté mais timing incohérent | latences élevées, dérive temps, doublons | séquences, pacing, API synchronisée |
| Confusion simulation et PROFINET IO | E/S non accessibles / pas de trames | émulées en Simulink ; documenter bus physique hors périmètre |
| Double boucle AGC | oscillations, intégrateurs concurrents | retirer AGC V1 dans mode nouveau, conserver référence |
| Estimation H/d non identifiable | paramètres divergents, résidu incohérent | ajouter mesure indépendante ou scheduling connu |
| Gains commutés déstabilisent | oscillations à changement de régime | validation commutations, temps de résidence, repli |
| Charge non restaurable | réserve saturée et fréquence insuffisante | restauration conditionnelle, reconnaître infeasibilité |
| PLC trop lent | dépassement cycle, gigue | pré-calcul gains, ordre réduit, optimiser calcul |
| Comparaison biaisée | contrôleur avancé voit états vrais | mêmes capteurs, jeux de test distincts |
| Perte CPU/communication | stale data, état disjoncteur inconnu | watchdog, blocage restauration, réconciliation, alarme |
| Dérive du périmètre | ajout de nombreux algorithmes sans validation | gates et priorité LQI + observateur + RLI |

## 15. Références techniques et ressources

Documentation officielle à consulter pour l'installation exacte, versions et licences :
- MathWorks, [Get Started with OPC UA in Simulink](https://www.mathworks.com/help/icomm/ug/get-started-opc-ua-simulink.html) (blocs disponibles depuis R2024a).
- MathWorks, [OPC UA Read](https://www.mathworks.com/help/icomm/ug/opcuaread.html), [Industrial Communication Toolbox](https://www.mathworks.com/products/industrial-communication.html). Les pages courantes peuvent décrire des ajouts postérieurs à R2024a ; vérifier aide locale.
- Siemens, [Communication PLCSIM Advanced V20](https://docs.tia.siemens.cloud/r/simatic_s7_1500_et_200mp_manual_collection_enus_20/comprehensive-information/cpu-function-manuals/s7-plcsim-advanced/communication-paths/communication) : OPC UA via TCP/IP, pas via mode PLCSIM seul.
- Siemens, [Restrictions des CPU simulées V20](https://docs.tia.siemens.cloud/r/simatic_s7_1500_et_200mp_manual_collection_frfr_20/comprehensive-information/cpu-function-manuals/s7-plcsim-advanced/product-overview/differences-between-a-simulated-and-a-real-cpu/restrictions-for-all-supported-cpus) : bus PROFINET IO et PROFIBUS DP non simulés.
- Siemens, [PUT/GET STEP 7 V20](https://docs.tia.siemens.cloud/r/en-us/v20/editing-devices-and-networks/configure-networks/communication-via-connections/working-with-connections/s7-connections-using-put-and-get-instructions/basic-information-on-communication-via-the-put/get-instruction).
- Siemens, [PLCSIM Advanced API](https://developer.siemens.com/s7-plcsim-advanced/overview.html), [IInstance](https://developer.siemens.com/s7-plcsim-advanced/cpp-headers/interfaceSiemens_1_1Simatic_1_1Simulation_1_1Runtime_1_1IInstance.html), [exemple historique SIMATIC/Simulink 109749187](https://support.industry.siemens.com/cs/ww/en/document/109749187). Compatibilité binaire de l'exemple avec R2024a/V7 non confirmée.
- MathWorks, [dlqr](https://www.mathworks.com/help/control/ref/lti.dlqr.html), [lqi](https://www.mathworks.com/help/control/ref/ss.lqi.html), [place](https://www.mathworks.com/help/control/ref/place.html).
- P. Kundur, Power System Stability and Control, McGraw-Hill, 1994.
- K. J. Åström et B. Wittenmark, Adaptive Control, 2e édition, 1995.
- IEC 61131-3 (langages PLC), IEC 62541 (OPC UA), IEC 62443 (sécurité industrielle), IEC 61850 (communication des systèmes électriques), guides IEEE/ANSI de protection fréquentielle : références de contexte, aucune conformité déclarée.

## 16. Décisions ouvertes et statut réel

Décisions à confirmer par essais : version/firmware des CPU, licences, édition WinCC, période OPC UA et Ts, méthode de synchronisation définitive, instrumentation accessible, limites physiques de commande, modèle d'incertitudes, paramètres de l'observateur et de scheduling, politique de repli, seuils de performance. Les seuils V1 sont conservés pour comparaison uniquement. Toutes les données de démonstration, gains et performances futures doivent rester distingués des données réelles.

Les paramètres V1 et la logique ont été relus depuis les sources GitHub. Les calculs de conversion, rangs symboliques du modèle linéaire et cohérence de l'architecture ont été contrôlés sur papier. Aucun MATLAB, TIA Portal, PLCSIM Advanced ni WinCC n'a été exécuté lors de la rédaction ; aucune compilation, simulation, mesure de délai ou validation de gains V2.1 n'est revendiquée. La revue indépendante et les essais sont à réaliser pendant le développement.

La V2.1 est un démonstrateur d'ingénierie intégrée, non une protection réseau certifiée ni une revendication de nouveauté scientifique. Une éventuelle validation HIL ultérieure est hors périmètre actuel.
