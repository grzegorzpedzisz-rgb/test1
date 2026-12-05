import Foundation

let NOTATION: [(String, String)] = [
    ("R / R'", "prawa ściana – przód do góry / w dół"),
    ("L", "lewa ściana – przód w dół"),
    ("U / U'", "górna – przód ucieka w lewo / w prawo"),
    ("D", "dolna – przód jedzie w prawo"),
    ("F / B", "przednia / tylna zgodnie z zegarem (patrząc na nią)"),
    ("r, Rw", "dwie prawe warstwy naraz (szeroki ruch); 3Rw – trzy warstwy"),
    ("2R, 3R", "sama druga / trzecia warstwa licząc od prawej"),
    ("M", "środkowe warstwy między L i R, jak L"),
    ("E / S", "środkowa pozioma (jak D) / środkowa przednia (jak F)"),
    ("x y z", "obrót całej kostki jak R / U / F"),
]

func md(_ s: String) -> AttributedString {
    (try? AttributedString(markdown: s)) ?? AttributedString(s)
}
