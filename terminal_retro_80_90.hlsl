// Windows Terminal - effet CRT IBM PC DOS, rouge MDA, V2 VISUELLE
// Effet LOCAL a l'onglet (remplace experimental.retroTerminalEffect).
//
// Objectif V2 (choix : IBM DOS + rouge, palette MDA 4 niveaux,
// realisme maximal, etape visuelle) :
//   - Pixelisation 720x400 : le rendu moderne est re-echantillonne
//     sur la grille du mode texte VGA (80x25 cellules de 9x16 px),
//     puis remonte en "nearest" -> pixels epais et nets, comme sur
//     un vrai tube. C'est le changement le plus visible de la V2.
//   - Scanlines ALIG NEES sur la grille VGA (1 cycle par ligne de
//     pixel 400 lignes) au lieu d'une periode arbitraire en pixels
//     fenetre -> plus de moire avec la police.
//   - Grille d'ouverture (aperture grille) : fines bandes verticales
//     sombres, signature d'un tube couleur/monochrome.
//   - Reflet de verre : leger halo diagonal en haut a gauche,
//     comme une lumiere ambiante sur le verre bombe.
//   - Halo et persistance recalcules en texels VGA (1/720, 1/400)
//     et non en pixels fenetre -> bloom "epais", coherent avec
//     la resolution d'origine.
//
// Conserve de la V1 corrigee :
//   - Scanlines fixes (SCAN_DRIFT = 0), roll rare et faible,
//     flicker faible avec frac(), courbure moderee.
//
// Tous les effets sont reglables en haut. Mettre 0.0 pour desactiver.
// PIXELISE : 1 = pixelisation 720x400 active, 0 = rendu lisse moderne.
// Confort : gardez FLICKER <= 0.04.
//
// Note Windows Terminal : la variable Time du shader boucle toutes
// les 1000 secondes (voir BackendD3D.cpp de microsoft/terminal).
// Tout effet qui depend du temps ABSOLU (WARMUP) rejoue donc a chaque
// boucle : WARMUP est desactive par defaut pour cette raison. Les effets
// periodiques (FLICKER, ROLL) utilisent frac() et sont insensibles.
// Si tous les effets temporels sont a 0, Windows Terminal detecte que
// Time n'est plus utilise et arrete le redessin continu (economie GPU).

#define PIXELISE    1       // 1 = pixelisation VGA 720x400, 0 = off
#define COURBURE    0.03
#define SCANLINE    0.65
#define APERTURE    0.16    // grille d'ouverture verticale (0 = off)
#define LUEUR       0.55
#define GLARE       0.018   // reflet de verre diagonal (0 = off)
#define VIGNETTE    0.24
#define PHOSPHORE   0.065   // fond rouge tres sombre pour rendre les lignes visibles
#define FLICKER     0.015   // amplitude fluctuation luminosite (0 = off)
#define ROLL        0.03    // barre de rouleau vertical (0 = off)
#define ROLL_SPEED  0.02    // cycles/seconde (~50 s par traversee)
#define SCAN_DRIFT  0.0     // derive scanlines px/s (0 = fixes, authentique)
#define WARMUP      0.0     // flash d'allumage : 0 = off (rejoue tous les 1000 s a cause de la boucle Time de WT ; mettre 0.5 pour l'activer quand meme)
#define PERSIST     0.08    // trainee phosphore verticale (0 = off)
#define TAUI        6.2831853   // 2*pi, evite la repetition des decimales
#define LUMA        float3(0.299, 0.587, 0.114)  // ponderation de luminance

Texture2D shaderTexture;
SamplerState samplerState;

cbuffer PixelShaderSettings
{
    float Time;
    float Scale;
    float2 Resolution;
    float4 Background;
};

float4 main(float4 position : SV_POSITION, float2 tex : TEXCOORD) : SV_TARGET
{
    // --- Bombement du verre (distorsion barrel) ---
    float2 p = tex * 2.0 - 1.0;
    float2 distorted = p * 1.02;
    distorted *= 1.0 + COURBURE * float2(p.y * p.y, p.x * p.x);
    float2 uv = distorted * 0.5 + 0.5;

    // Cadre sombre hors du verre courbe (fait office de bezel).
    if (uv.x < 0.0 || uv.x > 1.0 || uv.y < 0.0 || uv.y > 1.0)
    {
        return float4(0.0, 0.0, 0.0, 1.0);
    }

    float2 pxWin = 1.0 / max(Resolution, float2(1.0, 1.0));
    float2 texelVga = float2(1.0 / 720.0, 1.0 / 400.0);

    // --- Pixelisation VGA 720x400 ---
    // On echantillonne le rendu moderne au centre de chaque texel
    // VGA : chaque pixel affiche devient un bloc 9x16 / 80x25.
    float2 sampleUv = uv;
    float2 texel = pxWin;
    if (PIXELISE)
    {
        sampleUv = (floor(uv / texelVga) + 0.5) * texelVga;
        sampleUv = saturate(sampleUv);
        texel = texelVga;
    }

    float3 base = shaderTexture.Sample(samplerState, sampleUv).rgb;

    // --- Halo phosphore (voisins a 1 texel VGA, pas 1 pixel fenetre) ---
    float3 cL = shaderTexture.Sample(samplerState, sampleUv + float2(-texel.x, 0.0)).rgb;
    float3 cR = shaderTexture.Sample(samplerState, sampleUv + float2( texel.x, 0.0)).rgb;
    float3 cU = shaderTexture.Sample(samplerState, sampleUv + float2(0.0, -texel.y)).rgb;
    float3 cD = shaderTexture.Sample(samplerState, sampleUv + float2(0.0,  texel.y)).rgb;
    float3 voisins = (cL + cR + cU + cD) * 0.25;
    float3 halo = max(voisins - base, 0.0) * LUEUR;
    // Une faible lueur de fond revele le balayage meme sur un ecran vide.
    // Elle reste assez sombre pour conserver le contraste du texte.
    float3 col = base + halo + PHOSPHORE * float3(1.0, 0.08, 0.06);

    // --- Persistance / flou vertical (2 et 4 texels VGA) ---
    if (PERSIST > 0.0)
    {
        float3 v1 = shaderTexture.Sample(samplerState, sampleUv + float2(0.0,  2.0 * texel.y)).rgb;
        float3 v2 = shaderTexture.Sample(samplerState, sampleUv + float2(0.0, -2.0 * texel.y)).rgb;
        float3 v3 = shaderTexture.Sample(samplerState, sampleUv + float2(0.0,  4.0 * texel.y)).rgb;
        float3 v4 = shaderTexture.Sample(samplerState, sampleUv + float2(0.0, -4.0 * texel.y)).rgb;
        float3 vbloom = (v1 + v2 + v3 + v4) * 0.25;
        float vLum = dot(vbloom, LUMA);
        col += vbloom * PERSIST * saturate(vLum);
    }

    float lum = dot(base, LUMA);

    // --- Scanlines ALIG NEES sur la grille VGA ---
    // Avec pixelisation : 1 cycle par ligne de pixel VGA (400 lignes).
    // Sans pixelisation : periode d'origine en pixels fenetre.
    float scanPhase;
    if (PIXELISE)
    {
        float scanCoord = uv.y * 400.0 + Time * SCAN_DRIFT * 0.01;
        scanPhase = 0.5 + 0.5 * cos(scanCoord * TAUI);
    }
    else
    {
        float period = max(Scale * 3.0, 2.0);
        float scanPos = uv.y * Resolution.y + Time * SCAN_DRIFT;
        scanPhase = 0.5 + 0.5 * cos(scanPos * TAUI / period);
    }
    col *= 1.0 - SCANLINE * scanPhase * (0.45 + 0.55 * saturate(lum));

    // --- Grille d'ouverture (bandes verticales) ---
    // Periode de 3 pixels fenetre (~ une triade RGB sur LCD).
    if (APERTURE > 0.0)
    {
        float grilleCoord = uv.x * Resolution.x;
        float gPhase = 0.5 + 0.5 * cos(grilleCoord * TAUI / 3.0);
        col *= 1.0 - APERTURE * gPhase * (0.45 + 0.55 * saturate(lum));
    }

    // --- Barre de rouleau vertical (rare et faible) ---
    if (ROLL > 0.0)
    {
        float rollPos = frac(Time * ROLL_SPEED);
        float d = uv.y - rollPos;
        d = d - floor(d + 0.5);
        float sigma = 0.045;
        float bar = exp(-(d * d) / (2.0 * sigma * sigma));
        col *= 1.0 + ROLL * bar;
    }

    // --- Flicker faible (frac() pour la precision sur la duree) ---
    if (FLICKER > 0.0)
    {
        float flick = 1.0 + FLICKER * (0.6 * sin(TAUI * frac(Time * 0.8))
                                      + 0.4 * sin(TAUI * frac(Time * 2.1)));
        col *= flick;
    }

    // --- Flash d'allumage (warm-up 1.2 s) ---
    // Desactive par defaut : Time boucle toutes les 1000 s dans
    // Windows Terminal, le flash rejouerait periodiquement.
    if (WARMUP > 0.0)
    {
        float t = clamp(Time / 1.2, 0.0, 1.0);
        col *= lerp(1.0 + WARMUP, 1.0, t);
    }

    // --- Reflet de verre (halo diagonal doux, haut-gauche) ---
    if (GLARE > 0.0)
    {
        float dist = length(uv - float2(0.25, 0.75));
        float g = pow(saturate(1.0 - dist * 1.4), 2.0);
        col += g * GLARE * float3(1.0, 0.95, 0.90);
    }

    // --- Vignette (coins plus sombres) ---
    float edge = saturate(dot(p, p) * 0.5);
    col *= 1.0 - VIGNETTE * edge;

    return float4(saturate(col), 1.0);
}
