# Direction artistique et technique

Cible : **Octopath Traveler II** pour l'image, **Sword of Mana** pour le combat,
**Ragnarok Online** pour le butin, l'équipement et la vie des villes, **Golden Sun 2** pour
l'exploration et les menus. Dans l'esprit, pas en copie.

## 1. Comment Acquire a construit le HD-2D

Sources principales :
- la conférence d'Acquire à l'Unreal Fest East 2018, « Nintendo Switch OCTOPATH TRAVELER
  はこうして作られた » (diapositives sur SlideShare, compte Epic Games Japan) ;
- l'interview d'Acquire et Square Enix sur Octopath Traveler II (Unreal Engine, 2023) ;
- le compte rendu d'Automaton sur la conférence de 2018.

### Le principe
- **Les décors sont en 3D, les personnages sont des feuilles de papier.** Ce sont des
  sprites animés image par image (Paper2D FlipBook dans Unreal Engine 4.18).
- La direction fixée dès le prototype tient en trois points :
  - des matériaux riches appliqués à la pixel art ;
  - un éclairage dynamique et riche ;
  - des post-effets qui donnent un aspect de **maquette miniature**.
- **Leur premier prototype « faisait vieille génération »** :
  - effets en pixels eux aussi ;
  - éclairage qui laissait voir les textures même dans le noir ;
  - profondeur de champ très grande, donc des pixels nets de près comme de loin.

  La correction a porté sur trois choses :
  - éclairage, matériaux et post-effets riches ;
  - densité de l'image et sens de l'échelle ;
  - un équilibre « nouvelle génération » qui ne trahit pas le souvenir.
- **Trois défauts d'échelle** identifiés et corrigés :
  1. un angle de vue trop large ;
  2. des maisons à l'échelle des personnages ;
  3. un niveau sans **dénivelé**.
- **OT2** :
  - images en plus haute résolution, « qui ont tout juste l'air d'appartenir à un jeu en pixel art » ;
  - personnages un peu moins grosse-tête ;
  - cartes en plus haute résolution, « d'aspect organique » ;
  - éclairage jour/nuit dynamique.

### Personnages
- Le personnage est découpé en parties. Des poses génériques sont faites par déformation
  (marionnette Photoshop), puis on remplace les parties pour chaque personnage. **Les pixels
  cassés sont retouchés à la main**, image par image.
- Ordre de grandeur relevé sur des sprites d'OT2 : environ **30 × 45 px**, soit environ 3,3 têtes.
  - Contraste fort : reflets presque blancs, ombres très sombres.
  - Contours sombres colorés, jamais noirs, interrompus côté lumière.
  - Visage lisible : un ou deux pixels d'œil avec un reflet.
  - Costumes en couches : col, ceinture, gants, bottes de couleur contrastée.
- Environ 350 images par personnage, multipliées par les tenues de métier.

### Matériaux du décor
Les matériaux sortent presque tous d'un même matériau maître.
- **UV monde** : la texture est projetée depuis la position dans le monde, avec une répétition
  tous les 2 m (le paramètre `ColorUVScale` vaut 200 cm). Un objet tourné ne fait donc pas
  tourner ses pixels. C'est surtout crucial pour le sol.
- **Texture sur les faces du dessus**, choisie selon la normale (mousse, herbe ou neige sur
  le haut des murs, des rochers et des toits).
- **Balancement** par déplacement de sommets. La couleur des sommets dit quelles parties
  bougent, avec trois balancements possibles (rouge, vert, bleu) : linge, bannières, feuillages.
- **Dégradé par objet**, à partir de sa position, pour casser la répétition des motifs
  (maisons).
- **Zones émissives** définies par un masque, avec une intensité réglable et un clignotement.
- **Fondu circulaire** à l'écran sur ce qui passe devant le personnage.

### Post-effets (« la grande clé du visuel »)
Ils viennent tous du volume de post-traitement d'Unreal Engine, et sont réglés carte par carte :
- étalonnage des couleurs ;
- bloom ;
- **profondeur de champ à bokeh** : flou fort devant et derrière, d'où l'effet maquette ;
- reflets d'objectif ;
- lumière ambiante par cubemap, pour que les ombres ne soient jamais toutes noires ;
- vignettage.

L'écart entre la couleur brute, puis avec éclairage, puis avec post-effets est spectaculaire
sur leurs diapositives.

Chez nous, chaque zone a son étalonnage (`content/grades.json`, clé `grade` des zones de la
carte) : couleur du soleil, de l'ambiance et du brouillard, teintes des ombres et des
lumières, saturation, contraste. Il suit le héros avec un fondu quand il change de zone.
Le feuillage prend la saison de l'endroit où il pousse (carte des saisons floutée aux
lisières) : Brumeval en fin d'été, le Bois de la Brume en automne cuivré, la Clairière du
Gardien sous le givre.

### Terrain
- Les cartes importantes sont d'abord **dessinées par-dessus une maquette grise**, puis
  construites.
- Leur éditeur de cartes maison travaille **par blocs de 1 m** :
  - pentes et passages qui se croisent sur plusieurs niveaux ;
  - chemins par mélange de matériaux ;
  - pièces modulaires posées ensuite.
- Le résultat est un **relief en terrasses empilées** : falaises de terre et de roche, dessus
  en herbe. Le reste est fait avec le terrain sculpté (*Landscape*), les rivières sur courbe
  (*spline*) et la végétation dispersée (*Foliage*) d'Unreal Engine.
- Caméra fixe pendant l'exploration (OT2) :
  - chaque endroit intéressant tient dans un écran ;
  - des coffres visibles mais qu'on se demande comment atteindre ;
  - échelles, canots, endroits qu'on ne soupçonnait pas.

### Intérieurs
- Les intérieurs sont à **l'échelle 1/2**. Le passage est sans coupure, par un déclencheur à
  la porte qui change :
  - les lumières ;
  - les post-effets ;
  - les objets affichés ;
  - la distance de caméra ;
  - la taille du personnage.

### Combat
- **Caméra** : légèrement de biais, avec un balancement léger en permanence. Mise en scène
  propre pour les gros coups.
- **Lumières** :
  - un Élan allume une lumière aux pieds du personnage ;
  - le soleil s'éteint pendant les effets lumineux, ce qui économise aussi du calcul ;
  - des lumières ponctuelles propres au combat donnent des ombres dynamiques.
- **Post-effets** : la profondeur de champ suit la caméra. Au Break, on ajoute une aberration
  chromatique et un ralenti.

## 2. Où nous en sommes (captures de décembre 2026)

| Acquire | Brumeval aujourd'hui |
|---|---|
| Terrasses, escaliers, plusieurs niveaux | Terrain presque plat |
| Arbres en volume (maillages 3D texturés en pixel art) | Arbres en sprites plats, clairsemés |
| Textures riches : mousse sur le dessus, dégradé par objet | Textures simples, uniformes |
| Lumière dure, ombres profondes, rayons, bokeh, vignettage fort | Lumière douce et plate, contraste faible |
| Écran dense en objets | Grands espaces vides |
| Sprites contrastés, détaillés, visage lisible | Sprites plats, visage vide |
| Une composition par écran | Une grande carte ouverte, sans cadrage |

## 3. Ce que nous faisons, techniquement

Tout est faisable sous Godot 4.8 (Forward+) :
- profondeur de champ près et loin, avec un bokeh rond ou hexagonal ;
- bloom (glow) ;
- brouillard volumétrique avec rayons de soleil ;
- ombres d'éclairage indirect (SSAO), éclairage indirect calculé à l'écran (SSIL) ;
- grand nombre de lumières ponctuelles avec ombres ;
- shaders sur mesure (UV monde, normale du dessus, balancement par couleur de sommets) ;
- MultiMesh pour la végétation.

**Godot ne nous limite pas.** Ce qui manque, c'est la direction artistique et la qualité des
ressources. Rester sur Godot permet en plus de tout générer depuis le code (scènes et shaders
en texte), et d'exporter le Mac et le Windows depuis la même machine. Unreal Engine ne
construit pas de version Windows depuis un Mac.

### Décor
1. **Éditeur de terrain par blocs de 1 m**, dans `content/maps` puis généré par `mapgen` :
   - hauteur par case, falaises en terrasses avec flancs de terre et de roche ;
   - escaliers, pentes, ponts reliés aux chemins.
2. **Matériau maître** pour tout le décor :
   - UV monde ;
   - texture du dessus (mousse, herbe) selon la normale ;
   - dégradé par objet, assombrissement en bas ;
   - masques émissifs ;
   - balancement par couleur de sommets.
3. **Arbres en volume** :
   - tronc et branches en maillage ;
   - feuillage en amas de plans texturés en pixel art, éclairés et qui projettent des ombres ;
   - sapins en étages de cônes.
   - Une forêt **dense**, avec un sous-bois en bordure et des cimes au premier plan.
4. **Éclairage** :
   - soleil fort et chaud, ombres nettes et profondes, lumière ambiante froide ;
   - rayons de lumière ;
   - lumières ponctuelles partout (lanternes, fenêtres, forge).
   - Réglage par zone.
5. **Post-effets** :
   - bokeh avant et arrière plus marqué ;
   - bloom ;
   - étalonnage chaud ;
   - vignettage plus fort ;
   - aberration chromatique au Break.
6. **Composition par écran** : la place, le pont du moulin, la lisière, la clairière. Chaque
   cadre est dessiné avec un premier plan, un sujet, un arrière-plan, du dénivelé et des
   coffres. **Toutes les maisons s'ouvrent.**

### Personnages
- Proportions et taille inchangées (environ 45 px).
- Nouveau rendu :
  - éclairage en trois tons tranchés, reflets presque blancs ;
  - contours colorés interrompus côté lumière, lignes intérieures entre les parties ;
  - visage avec œil et reflet ;
  - costumes en couches.
- Armes **au fourreau** hors combat (épée à la hanche, arc et bâton dans le dos), dégainées en
  combat.
- Animations : course, roulade, parade, charge sur trois crans, tir, incantation, attaques
  refaites avec anticipation, arc de mouvement et retour.

## 4. Gameplay et systèmes

- **Sword of Mana** :
  - combat en temps réel, combo et attaque chargée ;
  - roulade, parade et parade parfaite qui étourdit ;
  - classes aux styles distincts (épée au corps à corps, arc et magie à distance).
- **Ragnarok Online**, pour toute la progression et la personnalisation :
  - **Évolutions de classe** : on commence Novice, on choisit une première classe (Épéiste,
    Mage, Archer, Acolyte…), puis une classe avancée qui se divise en deux branches
    (Chevalier ou Croisé, Sorcier ou Sage…).
  - **Deux niveaux** : un niveau de personnage, qui donne des points de caractéristiques, et un
    niveau de classe, qui donne des points de compétences. Chaque classe a son arbre de
    compétences.
  - **Caractéristiques à répartir soi-même** : Force, Agilité, Vitalité, Intelligence,
    Dextérité, Chance.
  - **Personnalisation visible sur le sprite** : coiffures et couleurs, couvre-chefs (haut,
    milieu, bas), cape, arme.
  - **Équipement à emplacements** :
    - tête ×3, armure, arme, bouclier, cape, chaussures, accessoires ×2 ;
    - objets à icône et à rareté ;
    - cartes de monstres à sertir dans l'équipement.
  - **Butin** qui jaillit du monstre et se ramasse au sol ; chiffres de dégâts qui
    rebondissent.
  - **Villes pleines de vie** : PNJ nombreux, bulles, animaux, marchands.
- **Golden Sun 2** :
  - menus colorés, une icône pour tout ;
  - exploration avec des capacités utilisables sur le terrain (pousser, faire pousser, geler)
    pour atteindre coffres et passages.
- **Octopath Traveler II** :
  - le Break (bouclier, faiblesses révélées) et l'Élan ;
  - jour/nuit qui change le comportement des PNJ.

## 5. Demandes notées (backlog)

**Ordre de travail (retours de partie du 18 décembre 2026)**, du plus important au moins.
*(fait)* marque ce qui est livré et vérifié.

1. **Bugs qui cassent la partie** :
   - le héros se coince dans le décor et dans les reliefs, certains passages sont bloqués
     *(fait)* ;
   - il traverse les textures des reliefs *(fait)* ;
   - il entre dans les ruisseaux sans nager et s'y bloque *(fait)* ;
   - des PNJ se coincent dans les escaliers *(fait : 132 trajets sondés, aucun arrêt)* ;
   - une fois dans un ruisseau, on n'en ressort plus ; et on y marche au lieu d'y nager
     (la nage doit se voir : corps dans l'eau, brasses) *(fait : gués où l'on marche et se
     bat, fosses où l'on nage, berges à 30° au plus)* ;
   - le plan du village : chemins qui ne mènent nulle part, pont qui finit dans une maison
     *(fait ; le générateur refuse désormais un plan fautif)*.
2. **Commandes** :
   - Maj sert à sprinter *(fait)* ;
   - tout se joue aussi au clavier seul, des touches doublent le clic et le clic droit
     *(fait)* ;
   - la charge passe sur le clic gauche maintenu (appui court : enchaînement, appui long :
     coup chargé), ce qui libère le clic droit pour autre chose *(fait)* ;
   - ciblage automatique : un sort ou un coup part vers l'ennemi visé par défaut (le plus
     proche) tant qu'on ne vise pas franchement ailleurs ; préférence réglable : le plus
     proche, le plus loin, le moins de PV. Vaut pour la distance comme pour la mêlée
     *(fait : anneau doré sous la cible, réglage dans Menu › Commandes)*.
3. **Vrais sons et vrais effets** :
   - plus aucun bruitage synthétisé : des banques gratuites et libres (Kenney en CC0 pour les
     impacts, les pas et le métal ; packs gratuits pour l'épée, le feu, la glace, la foudre)
     *(fait)* ;
   - effets faits de vraies textures (pack de particules Kenney, CC0) : entailles, flammes,
     fumée, débris, ondes de choc, étincelles électriques *(fait)* ;
   - les coups des monstres au sol sont refaits : onde de choc, poussière, débris, fissure au
     sol, secousse *(fait)* ; les zones d'alerte cessent d'être des aplats orange *(fait :
     liseré net, lueur vers l'intérieur, ondes puis front qui avance, éclat au coup)* ;
   - chaque coup et chaque sort est peaufiné, dans un rendu moderne ;
   - les projectiles réagissent à ce qu'ils touchent (ennemi, mur, arbre, sol) : un sort
     (feu, glace, eau, arcane) éclate sur place avec sa lumière ; une flèche, un kunaï, un
     shuriken se plante et reste un instant planté ; chaque cas a son bruitage *(fait pour
     les flèches et les sorts ; kunaïs et shurikens prendront le même chemin quand une
     classe les lancera)* ;
   - image moins terne : plus de contraste entre la lumière et l'ombre *(fait)*.
4. **Moteur de pixel art** (demande du 18 décembre) : un vrai moteur de personnage, de
   bruitages, d'effets, et non des pixels posés au hasard par le code ; il s'appuie sur les
   ressources fournies (dossier Téléchargements, pour l'analyse seulement : rien d'Octopath
   dans le dépôt). Gestes de combat propres à l'arme d'abord (la masse frappe en masse, le
   bâton tournoie, la dague pique), puis à la classe qui la porte ; rien de générique.
   L'arme est une couche à part, dessinée d'après l'objet équipé : un sabre ramassé se voit
   sur le personnage, dans chaque geste (de même, plus tard, bouclier et tenue).
5. **Interface** : encore trop pauvre, à reprendre en grand (cadres, textures, typographie,
   menus, info-bulles).
6. **Vie du village et du décor** :
   - le forgeron frappe l'enclume, chaque PNJ fait quelque chose ;
   - les maisons ne se ressemblent plus : des modèles avec leurs variantes (forge, écurie,
     auberge, taverne, échoppe, moulin…) ;
   - ruisseaux vivants : grenouilles, poissons, plusieurs profondeurs (gué, eau où l'on nage) ;
   - fleurs et végétation plus abondantes.
7. **Contenu** :
   - monstres élites, embuscades, camps de bandits dans la forêt (feux, tentes, palissades,
     sentinelles) ;
   - familles d'armes par classe (voir la section 7).

Déjà fait le 18 décembre : chaque classe a sa ressource, sa mécanique signature et ses mécaniques
cachées ; barre de compétences à icônes ; carte du héros avec portrait et jauges animées ;
dock de menus en bas à droite (Sac B, Sphérier G, Statut C, Commandes, Système Échap), liste
dans `content/controls.json` ; un clic sur le dock n'attaque pas.

- **Combat** :
  - attaque vers la souris ;
  - archer et arcaniste uniquement à distance, avec des flèches et des projectiles magiques refaits ;
  - roulade (sur une touche à part, Maj devenant le sprint) ;
  - parade, et parade parfaite qui étourdit ;
  - attaque lourde à charger sur trois crans, qu'on peut lâcher avant ;
  - course ;
  - impact des coups, des sorts et des compétences ;
  - barres de vie des ennemis ;
  - chiffres de dégâts vivants.
- **Morts des monstres** :
  - découpes : le sprite tranché en deux le long du coup, les moitiés qui glissent ;
  - exécutions : un coup de grâce mis en scène sur un ennemi brisé ou presque mort ;
  - éclats, giclées, dissolution selon le type de monstre.
- **Personnages** : armes au fourreau hors combat ; sprites dans l'esprit d'OT2.
- **Objets** : butin, rareté, équipement, consommables, une icône pour tout.
- **Menus** refaits avec fonds, textures et icônes, une police plus belle, et la fenêtre de
  talents qui se ferme. Dans le créateur, le personnage ne tourne plus tout seul.
- **Carte** : carte du monde et mini-carte.
- **Exploration à la Golden Sun 2** : platforming et énigmes (sauts, blocs à pousser, lianes,
  pouvoirs utilisables sur le terrain).
- **Émotions** : bulles au-dessus des personnages à la Golden Sun (« ! », « ? », goutte, cœur,
  colère).
- **Voix des dialogues** par synthèse vocale locale et libre (Piper, licence MIT, ou Kokoro,
  licence Apache 2.0), générée au moment de la construction du jeu.
- **Vie partout** : PNJ nombreux avec leurs routines, animaux, oiseaux, papillons, poissons.
  Certains PNJ bougent selon une activité et un trajet : le forgeron va de l'enclume au tonneau,
  la marchande fait le tour de son étal, un villageois traverse la place, un garde fait sa
  ronde. Les autres restent à leur poste avec des gestes.
- **Sons de vie** : vent dans les feuilles, insectes, grillons, rivière, oiseaux, chouette,
  grenouilles et enclume sont en place. À venir : des cris liés aux animaux visibles (poules,
  chiens, chevaux) et des bruits de village (porte, seau, conversations lointaines).
- **Saut et nage** :
  - Espace sert à sauter, avec des animations d'élan, de vol et de réception ;
  - la roulade passe sur une autre touche ;
  - le héros nage en eau profonde, avec des sprites de nage, des remous et des éclaboussures.
- **Lumière naturelle** : ciels HDRI libres (Poly Haven, CC0) pour la lumière ambiante et les
  reflets de l'eau, fondus selon l'heure (aube, jour, crépuscule, nuit).
- **Moteur** : on reste sur Godot. On reconsidère si un besoin concret le bloque.
- **Musique** dans l'esprit d'Octopath Traveler : orchestre, piano, cordes.
- **Interface de jeu** : en haut à gauche, le portrait du héros avec ses barres de vie et de
  ressource, texturées et animées (reflet qui court, perte qui s'efface en traînée).
- **Classes** : tous les archétypes classiques (guerrier, chevalier, paladin, chevalier noir,
  voleur, archer, magicien, nécromancien, prêtre, alchimiste…), chacun avec deux évolutions
  (d'autres plus tard). La progression passe par un **sphérier** commun à toutes les classes
  (voir plus bas), épais et plein de choix, qui laisse une liberté totale : un guerrier peut
  être purement physique, magique, de feu, de glace ou de poison. Les affinités élémentaires
  et les modificateurs ne sont jamais réservés à une classe.

## 6. Étude des captures d'OT1 et d'OT2 (pixel par pixel)

Sources : trois captures de forêt (Wishvale, chemin de forêt de CotC, Alfyn) et la planche de
sprites de Crick (OT2). Elles servent de référence seulement ; aucun de leurs assets n'entre
dans le jeu.

**Sol**
- L'herbe est un tissage de minuscules croissants (3 à 5 px) : des brins couchés qui se
  recouvrent comme des écailles. Il n'y a jamais d'aplat.
- Le décor est environ deux fois plus fin que les sprites (un pixel de sprite fait à peu près
  deux texels de sol à l'écran).
- Les chemins sont doux et gris-beige, avec des taches de lumière floues.

**Terrasses**
- Le dessus est herbu et déborde en lèvre arrondie, frangée.
- Juste dessous passe une bande d'ombre profonde, puis quelques pierres claires.
- Les marches font 0,5 à 1 m et s'empilent par trois ou quatre.

**Arbres**
- Ce sont des volumes. Les sapins sont faits de centaines de petites touffes (4 à 8 px) : un
  croissant clair sur le dessus, une ombre dessous, une silhouette dentelée, un tronc visible
  en bas.
- Les buissons sont des grappes de feuilles dont chacune est éclairée selon son orientation,
  avec des pointes d'automne (rouille, orange) dans le vert.

**Plantes** : de longs brins isolés, des fougères, de petites fleurs bleues, blanches et mauves,
le tout en abondance.

**Lumière**
- Des taches de soleil passent à travers le feuillage, et les ombres sont presque noires.
- Les avant-plans (troncs, buissons au bord de l'écran) sont sombres et très flous. Le flou de
  profondeur est fort en haut et en bas de l'image, comme une maquette.
- Les zones claires ont un halo. Une brume lumineuse et des rayons de soleil traversent
  l'image.
- Les hautes lumières sont jaune-vert et chaudes, les ombres bleu-vert.

**Sprites (Crick)**
- Proportions : environ 32 × 50 px, une tête d'environ un tiers de la hauteur.
- Contours sombres mais colorés.
- Couleurs : des milliers de nuances (les sprites sont des montages retouchés, pas une
  palette fermée). Le métal est presque noir avec des reflets argentés posés au pixel ; les
  cheveux sont faits d'amas clairs bruités.
- Animations :
  - sur le terrain : marche et course dans quatre directions, gestes de dialogue ;
  - en combat : garde de trois quarts, coups avec la traînée blanche dessinée dans le sprite,
    arme levée pour les techniques, blessure, à genoux, au sol, victoire, objet ;
  - la cape qui flotte ;
  - l'arme au fourreau sur le terrain, dégainée en combat.

**Sprites (Osvald, érudit, Champions of the Continent)**
- Format : environ 30 × 42 px dans des cases de 44 px, et seulement 93 couleurs pour toute
  la planche. Le jeu mobile tient une palette fermée, ce qui est le bon modèle pour nous.
- Contours bruns foncés (jamais noirs) autour du manteau. Les cheveux longs sont faits de
  mèches de pixels clairs sur un fond moyen. Le regard est un éclat cyan de 2 px.
- Animations :
  - terrain : marche dans quatre directions, lanterne à la main dans l'ombre ; course
    penchée en avant, cheveux et pans du manteau en retard ;
  - incantation : les deux bras levés, mains lumineuses (la magie elle-même est un effet à
    part) ;
  - attaque au livre : le grimoire rouge sort et se lève au-dessus de la tête à deux mains,
    passe par-dessus l'épaule puis s'abat vers l'avant. Les poses d'impact sont tenues
    plusieurs images, et l'objet n'existe que pendant le coup ;
  - fin : blessure, à genoux (vie basse), au sol, victoire, objet.
- À retenir pour nos mages : un coup au corps à corps avec l'objet du métier (livre, bâton,
  fiole), dégainé seulement pendant le coup, en plus des sorts à distance.

**Paquet de planches d'OT2** (Hikari et Throne au choix du héros, PNJ et invités Malaya, Jigo,
Kazan et Oboro, Mugen et Rai Mei, boss Zeto, Kaldena, Claude et Vide)
- **Héros (Hikari)** :
  - un sprite d'environ 32 × 50 px et un liseré d'un pixel, toujours coloré (prune, brun,
    bordeaux) ;
  - la peau sur quatre tons, l'œil fait d'un pixel sombre et d'un reflet ;
  - des cheveux noir-violet relevés de grappes gris-bleu, un rouge sur trois tons, le métal
    posé en reflets isolés et des points d'or sur les bordures ;
  - de 1 200 à 1 400 couleurs par planche.
- **PNJ (Malaya)** :
  - marche et repos dans quatre directions ;
  - une dizaine de gestes de dialogue : bras croisés, mains sur la tête, bras levés, poing
    serré, désigner ;
  - course, chute et position assise.
  - C'est ce répertoire qui donne de la vie aux habitants. Il nous faut le même pour nos PNJ,
    couplé aux bulles d'émotion.
- **Boss (Zeto, Claude)** :
  - trois à six fois la taille d'un héros, dessinés avec la même finesse ;
  - des poses d'attaque tenues sur plusieurs images ;
  - les traînées (chaîne, lame, tir) sont peintes dans le sprite : arcs blancs, éclairs jaunes
    au bout du canon. Le décor de la pose (rocher, trône) fait partie du sprite.
- **Invitée (Rai Mei)** : une arme d'hast, une monture avec son propre cycle de galop, des
  projectiles lancés sous forme de petits sprites à part.
- **Ce qu'on en tire** :
  - nos sprites passent à environ 32 × 50 px avec liseré coloré, reflets isolés et 4 tons par
    matière ;
  - chaque PNJ reçoit des gestes ;
  - les traînées d'attaque sont dessinées dans les images de coup ;
  - les boss sont de grands sprites peints.

## 7. Identité des classes

Chaque classe se joue autrement. Cinq choses la définissent :
- sa ressource et la façon de la remplir ;
- sa mécanique signature, visible et apprise dès les premiers combats ;
- son geste de mobilité ;
- ses compétences ;
- ses mécaniques cachées, jamais expliquées à l'écran. On les découvre en jouant, et des
  PNJ ou des descriptions de talents y font allusion.

**Commandes communes** :
- visée à la souris, ou au stick avec une aide à la visée ;
- clic gauche : coup léger ;
- clic droit : coup lourd, ou geste signature ;
- 1 à 4 : compétences ;
- Maj : mobilité ;
- R : Élan ;
- Espace : saut (prévu).

La barre de compétences en bas de l'écran montre ces sept gestes avec leurs icônes.

### Lame errante (épéiste) : la Fureur
- **Ressource**, la Fureur (0 à 100, démarre vide) :
  - +7 par coup porté, +10 par coup reçu, +15 quand un bouclier se brise ;
  - se vide de 6 par seconde après 4 secondes sans combattre.
- **Signature**, l'attaque lourde à trois crans :
  - maintenir le clic droit charge un cran toutes les 0,35 seconde ; on avance au tiers de la
    vitesse pendant la charge ;
  - cran 1 : ×1, un point de bouclier ;
  - cran 2 : ×1,7, deux points et une onde ;
  - cran 3 : ×2,6, trois points, une onde large et un ralenti ;
  - à l'écran, pas d'anneau au sol : une aura en pixels enveloppe la silhouette, des flammes
    montent de la tête, l'énergie converge vers la lame ; elle passe du doré pâle à l'orange
    puis au rouge, et chaque cran fait jaillir des étincelles de la lame. Le Chasseur tend son
    arc avec la même aura, qui vire au doré sur la fenêtre parfaite.
- **Mobilité** : roulade invulnérable.
- **Compétences** (coût en Fureur) : Taille croisée (20), Lame ardente (35), Bond fendant
  (30), et Tourbillon (45) par talent.
- **Cachées** :
  - *Contre* : toucher un ennemi pendant qu'il prépare son coup l'interrompt, retire un point
    de bouclier de plus et double la Fureur gagnée ;
  - *Rage du désespoir* : sous 30 % des PV, Fureur gagnée ×2 et +15 % de critique ;
  - *Exécution* : un cran 3 sur un ennemi brisé sous 30 % des PV l'achève d'un coup mis en
    scène.

### Arcaniste (érudite) : le Mana et la Résonance
- **Ressource**, le Mana (grande réserve) :
  - se régénère vite (8 par seconde), mais seulement 1,2 seconde après le dernier sort ;
  - chaque éclat qui touche rend 2.
- **Signature**, la Résonance :
  - chaque sort d'élément allume une rune autour du héros (feu, glace, foudre, vent) ;
  - avec trois runes différentes, l'attaque lourde devient Cataclysme : rayon ×1,6, puissance
    ×2,5, toutes les runes à la fois. Les runes s'éteignent ensuite.
- **Mobilité** : clignement, une téléportation de 4 mètres vers la visée qui laisse un écho.
- **Combat uniquement à distance** : les coups légers sont des éclats arcaniques.
- **Compétences** (coût en Mana) : Boule de feu (8), Éventail de glace (12), Foudre au
  curseur (14), et Bourrasque (14) par talent.
- **Cachées**, les réactions élémentaires. Un ennemi garde 4 secondes la trace du dernier
  élément qui l'a touché. Le sort suivant réagit avec elle :
  - glace puis feu, *Vapeur* : dégâts ×1,6 ;
  - feu puis vent, *Embrasement* : le feu saute sur les ennemis à moins de 2,5 mètres ;
  - glace puis foudre, *Conduction* : la foudre rebondit sur deux ennemis proches ;
  - vent puis glace, *Blizzard* : l'ennemi est figé 1,2 seconde.

### Chasseur (archer) : la Concentration et le tir bandé
- **Ressource**, la Concentration (0 à 100) :
  - +6 par seconde à l'arrêt, +2 en marchant ;
  - un tir parfait rend 15.
- **Signature**, le tir bandé :
  - maintenir le clic droit bande l'arc en 0,7 seconde ;
  - une fois l'arc bandé, il scintille pendant 0,2 seconde ;
  - lâcher pendant ce scintillement donne un tir parfait : critique assuré, flèche perçante ;
  - lâcher trop tard : la flèche part avec 20 % de dégâts en moins, le bras tremble.
- **Mobilité** : saut arrière de 3,5 mètres, à l'opposé de la visée, face à la cible. Une
  flèche tirée pendant le saut est une flèche aérienne (+30 %).
- **Compétences** (coût en Concentration) : Pluie de flèches au curseur (30), Flèche de givre
  (20), Flèche explosive (25), et Volée en éventail (35) par talent.
- **Cachées** :
  - *Tir lointain* : au-delà de 8 mètres, +25 % de dégâts ;
  - *Embuscade* : la première flèche sur un ennemi qui ne vous a pas repéré est un critique
    assuré, doublé ;
  - *Point faible* : une flèche dans le dos d'un ennemi qui prépare son coup retire un point de
    bouclier de plus.

### Clerc (gardien de l'aube) : la Foi et les Sceaux
- **Ressource**, la Foi (0 à 100, démarre à 50) : +6 par coup de masse, +1 par seconde.
- **Signature**, les Sceaux :
  - chaque coup de masse pose un sceau sur l'ennemi (trois au plus) ;
  - le Châtiment les fait éclater : +60 % de dégâts par sceau, et le clerc se soigne de 4 %
    de ses PV par sceau.
- **Mobilité**, la garde de lumière (maintenir Maj) :
  - un bouclier frontal réduit les dégâts de 75 % ; on avance lentement ;
  - *parade parfaite* : un coup reçu dans les 0,2 premières secondes de garde est annulé.
    L'attaquant est étourdi 1,2 seconde et le clerc gagne 25 de Foi.
- **Compétences** (coût en Foi) : Aube sacrée, un soin (35), Rayon d'aube (15), Marteau sacré
  qui pose un sceau sur chaque ennemi traversé (25), et Jugement (45) par talent.
- **Cachées** :
  - *Contre-sacré* : après une parade parfaite, le prochain coup de masse dans les 1,5 seconde
    est un Châtiment gratuit ;
  - *Grâce* : un soin au-delà du maximum devient un voile de lumière qui absorbe les coups
    (jusqu'à 20 % des PV) ;
  - *Martyr* : sous 25 % des PV, les soins sont augmentés de 50 %.

### Les classes à venir, et leurs deux évolutions
| Famille | Ressource et signature | Évolutions | Exemple de mécanique cachée |
|---|---|---|---|
| Lame errante | Fureur, charge à trois crans | Chevalier, Chevalier noir (paie en PV) | Exécution |
| Clerc | Foi, Sceaux, garde | Paladin (auras), Prêtre (soins à distance) | Grâce |
| Arcaniste | Mana, Résonance | Sorcier élémentaire, Nécromancien (essence des morts, squelettes) | Réactions élémentaires |
| Chasseur | Concentration, tir bandé | Rôdeur (pièges, compagnon), Tireur d'élite | Embuscade |
| Voleur | Énergie qui revient vite, points de combo | Assassin, Pillard | *Dans le dos* : ×2,5 et critique assuré ; vol à la tire sur un coup dans le dos ; poisons qui se cumulent |
| Alchimiste | Réactifs, fioles lancées | Apothicaire, Artificier | Mélanges : deux fioles au même endroit réagissent |

Le sphérier reste libre : un guerrier peut devenir guerrier de feu, de glace ou de poison.
Les affinités élémentaires ne sont réservées à aucune classe.

### Butin et raretés (demande du 18 décembre 2026)

- Six raretés, chacune avec sa couleur : Commun (gris), Peu commun (vert), Rare (bleu),
  Épique (violet), Légendaire (orange), Mythique (rouge, au-dessus de Légendaire).
- Chaque arme est un objet unique : une base (épée longue, sabre…) avec ses stats implicites,
  renforcées par la rareté et le niveau de l'objet, plus des affixes tirés au sort (un par
  rareté au-dessus de Commun) et parfois un enchantement élémentaire. Une arme enchantée porte
  le nom de son élément (« Épée longue de feu ») ; ses attaques d'arme touchent aussi les
  faiblesses à cet élément et profitent de ses bonus.
- Au sol : l'arme elle-même, avec son nom au-dessus. Dès Rare, un faisceau fin de la couleur
  de la rareté monte vers le ciel, avec un halo au sol et des éclats qui filent vers le haut ;
  plus la rareté est haute, plus il est intense. Une arme enchantée brûle, gèle ou crépite au sol.
- En marchant dessus on la ramasse. Elle passe en main seulement si elle est plus rare (ou de
  même rareté et de plus haut niveau) et que la classe la manie. Une notification à droite montre
  l'icône de l'arme (son vrai sprite), son nom coloré, sa rareté et ce qui s'est passé.
- En main aussi, l'élément se voit : la lame prend la teinte de l'élément et des pixels de
  flamme, d'éclair ou de givre la lèchent ; des particules suivent la lame et laissent une
  traînée pendant les coups ; l'arc de l'attaque prend la couleur de l'élément et sème des
  éclats ; chaque coup d'arme enchantée éclate dans son élément. Réglages par élément dans
  `content/element_looks.json`.
- Le sac (menu Équipement) liste tout, trié par rareté, avec une fiche qui compare chaque objet
  à l'arme en main.
- Données : `content/rarities.json` (raretés, poids, puissance, faisceau),
  `content/affixes.json` (affixes et enchantements), `implicit` dans `content/weapons.json`.
  Les monstres ont une chance de butin et une chance (`loot_luck`) qui pousse vers les raretés hautes.

### Sphérier (demande du 18 décembre 2026)

Les arbres de talents par classe sont remplacés par un sphérier unique, dans l'esprit de celui
de Final Fantasy X, avec la densité de choix de l'arbre passif de Path of Exile.

- Une seule toile pour toutes les classes. Chaque classe part de son origine, au bord d'un
  anneau central qui relie les huit voies. Quatre voies ont une origine aujourd'hui (Lame,
  Chasseur, Arcanes, Aube) ; quatre attendent leurs classes (Ombre, Trépas, Poing, Rempart),
  mais on peut déjà y aller à pied.
- Chaque voie a trois allées. Deux anneaux relient les voies voisines. Deux roues entourent une
  sphère majeure, deux sphères majeures terminent les allées extérieures, et une clé de voûte
  termine l'allée centrale.
- Sphère : un petit bonus (stat, élément, famille d'arme). Sphère majeure : un bonus fort et
  nommé. Clé de voûte : une règle qui change la manière de jouer, avec un prix
  (Lame de verre, Vampire, Élan perpétuel, Sang bouillant, Résonance infinie, Bastion,
  Exécuteur, Briseur de remparts). Compétence : débloque un sort de la voie, utilisable par la
  classe dont c'est la voie.
- 3 points par niveau. Viser une sphère prend tout le chemin le plus court depuis ce qu'on
  possède, comme dans Path of Exile ; chaque sphère du chemin coûte un point.
- Réinitialisation gratuite pour l'instant (démo).
- La toile se génère : `tools/gridgen/spec.json` (voies, bonus, sphères majeures, clés),
  `uv run tools/gridgen/build.py` écrit `content/grid.json`. Les libellés et couleurs des
  effets sont dans `content/grid_mods.json`.

### Familles d'armes (demande du 18 décembre 2026)

Chaque classe manie quelques familles d'armes, comme dans Ragnarok Online et OT2. Une famille
peut servir à plusieurs classes. Chaque classe a ses armes de prédilection, avec tout leur
répertoire de coups, et des armes secondaires qu'elle peut porter avec moins d'atouts : la
dague est l'arme du voleur, mais un guerrier peut en prendre une.

La famille change le jeu, pas seulement les chiffres. Elle fixe :
- l'enchaînement et le coup chargé ;
- la portée et la vitesse ;
- les animations du sprite et l'icône ;
- les sons : souffle du geste, impact, son propre au métal ou au bois ;
- le type de dégâts (tranchant, perforant, contondant), ce qui compte pour les faiblesses.

**Les mains.** Une arme se tient à une main ou à deux mains. À une main, la main gauche reste
libre pour un bouclier (garde, parade, coup de bouclier), une seconde arme (deux dagues, deux
épées : enchaînements plus vifs, pas de garde) ou un objet de lanceur (grimoire, orbe, totem).
À deux mains : plus de portée, plus de dégâts, et la charge brise mieux les boucliers.

| Famille | Mains | Dégâts | Geste | De prédilection | Aussi possible |
|---|---|---|---|---|---|
| Épée | 1 | tranchant | enchaînement équilibré, charge à trois crans | Lame errante, Chevalier | Voleur, Paladin, Chevalier noir |
| Épée à deux mains (espadon) | 2 | tranchant | lent, large, brise les boucliers | Chevalier noir, Lame errante | Chevalier |
| Rapière | 1 | perforant | estocades rapides, ripostes | Duelliste (évolution à venir) | Lame errante, Voleur |
| Dague | 1 | perforant | très rapide, coups dans le dos, se porte par deux | Voleur, Assassin, Pillard | Lame errante, Chasseur, Arcaniste |
| Hache | 1 | tranchant | lourde, saignements | Pillard | Lame errante, Chevalier noir |
| Hache à deux mains | 2 | tranchant | balayages, coups qui enchaînent sur l'élan | Pillard, Chevalier noir | Lame errante |
| Masse | 1 | contondant | sonne, brise les gardes | Clerc, Paladin | Lame errante, Prêtre |
| Marteau de guerre | 2 | contondant | onde de choc au sol, renverse | Paladin | Clerc, Chevalier |
| Fléau | 1 | contondant | ignore une partie de la garde, frappes en arc | Chevalier noir, Clerc | Paladin, Pillard |
| Lance | 2 | perforant | longue portée, estocades, charge en courant | Chevalier | Paladin, Lame errante |
| Hallebarde | 2 | tranchant et perforant | fauche en arc, tient les ennemis à distance | Chevalier | Chevalier noir |
| Faux | 2 | tranchant, ombre | larges fauchages, vole la vie | Nécromancien | Chevalier noir |
| Poings, griffes | 2 | contondant | rafales, enchaînements longs | Moine (à venir) | Pillard, Voleur |
| Fouet | 1 | tranchant | portée moyenne, attire, désarme | Dompteur (à venir) | Voleur, Rôdeur |
| Bâton | 2 | contondant, magie | frappes courtes ; canalise les sorts | Arcaniste, Sorcier, Prêtre | Clerc, Nécromancien |
| Baguette, sceptre | 1 | magie | sorts plus rapides, main gauche libre | Sorcier, Nécromancien, Prêtre | Arcaniste, Clerc |
| Arc | 2 | perforant | tir bandé, flèches spéciales | Chasseur, Rôdeur, Tireur d'élite | Voleur |
| Arbalète | 2 | perforant | carreaux lourds, recharge, perce les armures | Tireur d'élite | Chasseur, Artificier |
| Fioles, bombes | 1 | élément | lancer en cloche | Alchimiste, Artificier | Pillard |

| Main gauche | Effet | Qui |
|---|---|---|
| Bouclier | garde et parade, coup de bouclier, réduit les dégâts de face | Chevalier, Paladin, Clerc, Lame errante |
| Seconde arme | enchaînements plus vifs, pas de garde | Voleur, Assassin, Pillard, Lame errante |
| Grimoire, orbe, totem | renforce une école de magie, ressource en plus | Arcaniste, Sorcier, Nécromancien, Prêtre |
| Carquois spécial | flèches élémentaires, munitions rares | Chasseur, Rôdeur, Tireur d'élite |

Aujourd'hui : épée (Lame), bâton (Arcaniste), arc (Chasseur), masse (Clerc), sans main gauche. Les sons sont déjà
rangés par famille (souffle et impact propres à chaque arme).
