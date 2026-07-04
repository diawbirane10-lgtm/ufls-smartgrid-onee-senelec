# Relais de delestage frequence-metrique (UFLS) - Smart Grid

Projet portfolio de modelisation systeme d'un relais automate de delestage de charges
(Under-Frequency Load Shedding), applique a deux cas d'etude africains : le reseau
interconnecte **ONEE (Maroc)** et le reseau **SENELEC (Senegal)**.

## Objectif

Simuler la reponse en frequence d'un reseau electrique apres une perte de production
(reglage primaire par statisme + reglage secondaire AGC), et commander un relais
automate (machine a etats) qui deleste des paliers de charge lorsque la frequence
chute sous des seuils critiques, puis restaure automatiquement la charge une fois
la frequence stabilisee.

## Structure des fichiers

- `params/params_ONEE.m`, `params/params_SENELEC.m` — parametres des deux reseaux
  (inertie H, statisme R, amortissement D, gain AGC, seuils de delestage/restauration)
- `modules/grid_dynamics.m` — dynamique frequence-puissance (equation de swing +
  gouverneur a statisme + reglage secondaire AGC)
- `modules/ufls_automaton.m` — automate UFLS pur MATLAB (NORMAL, ALERT, SHED1,
  SHED2, SHED3, RESTORE) avec temporisations de confirmation/restauration
- `main_simulation.m` — boucle temporelle complete (perturbation + automate + dynamique)
- `postprocess.m` — figures (frequence, reserve primaire, delestage, etat automate)
- `run_all.m` — lance les deux cas + tableau comparatif + sauvegarde resultats
- `validate_project.m` — controles automatiques (pas d'effondrement, delestage
  declenche, reseau restaure, bornes respectees)
- `build_stateflow.m` — genere un vrai modele Simulink + **Stateflow chart** (relais
  reel avec etats/transitions graphiques) reproduisant l'automate MATLAB, en boucle
  fermee avec la dynamique reseau

## Utilisation

```matlab
r = main_simulation('ONEE');      % ou 'SENELEC'
postprocess(r);

run_all('ALL');                   % les deux cas + resultats/summary.csv
validate_project();               % controles automatiques

build_stateflow('ONEE');          % genere sf_ufls_onee.slx (Stateflow reel)
```

## Resultats de reference (calibres pour un cycle complet)

| Cas     | f nadir  | Delestage max | Delestage final | Restaure |
|---------|----------|----------------|-------------------|----------|
| ONEE    | 48.96 Hz | 10 %           | 0 %               | Oui      |
| SENELEC | 48.98 Hz | 12 %           | 0 %               | Oui      |

Le modele Stateflow genere (`sf_ufls_onee.slx` / `sf_ufls_senelec.slx`) a ete
valide par comparaison point par point avec le modele MATLAB pur : ecart max
0.006 Hz sur 200 s de simulation.

## Limites

Modele de reglage frequence-puissance agrege (1 machine equivalente), pas de
representation topologique du reseau (lignes, jeux de barres multiples). Les
parametres de reseau (inertie, capacite installee, ampleur de la perturbation)
sont des hypotheses d'ingenierie plausibles pour la demonstration, pas des
donnees officielles ONEE/SENELEC.
