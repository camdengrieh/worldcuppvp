// Display metadata for the 48 World Cup 2026 teams used in the scaffold deploys.
// Codes are 3-letter FIFA team codes (uppercase). Emoji is the Unicode flag
// approximation for fast rendering before SVG art is added at public/flags/.

export const TEAMS = {
  // Group A
  MEX: { name: "Mexico", flag: "🇲🇽", color: "#006847", groupId: 0 },
  CAN: { name: "Canada", flag: "🇨🇦", color: "#FF0000", groupId: 0 },
  NOR: { name: "Norway", flag: "🇳🇴", color: "#EF2B2D", groupId: 0 },
  EGY: { name: "Egypt", flag: "🇪🇬", color: "#CE1126", groupId: 0 },
  // Group B
  USA: { name: "United States", flag: "🇺🇸", color: "#3C3B6E", groupId: 1 },
  JPN: { name: "Japan", flag: "🇯🇵", color: "#BC002D", groupId: 1 },
  DEN: { name: "Denmark", flag: "🇩🇰", color: "#C8102E", groupId: 1 },
  AUS: { name: "Australia", flag: "🇦🇺", color: "#00843D", groupId: 1 },
  // Group C
  CHO: { name: "Canada Host", flag: "🇨🇦", color: "#FFFFFF", groupId: 2 },
  CRO: { name: "Croatia", flag: "🇭🇷", color: "#F12C29", groupId: 2 },
  SEN: { name: "Senegal", flag: "🇸🇳", color: "#00853F", groupId: 2 },
  IRN: { name: "Iran", flag: "🇮🇷", color: "#239F40", groupId: 2 },
  // Group D
  ENG: { name: "England", flag: "🏴󠁧󠁢󠁥󠁮󠁧󠁿", color: "#CE1124", groupId: 3 },
  SWE: { name: "Sweden", flag: "🇸🇪", color: "#006AA7", groupId: 3 },
  ECU: { name: "Ecuador", flag: "🇪🇨", color: "#FFD700", groupId: 3 },
  QAT: { name: "Qatar", flag: "🇶🇦", color: "#8D1B3D", groupId: 3 },
  // Group E
  ARG: { name: "Argentina", flag: "🇦🇷", color: "#75AADB", groupId: 4 },
  BEL: { name: "Belgium", flag: "🇧🇪", color: "#FAE042", groupId: 4 },
  MAR: { name: "Morocco", flag: "🇲🇦", color: "#C1272D", groupId: 4 },
  KSA: { name: "Saudi Arabia", flag: "🇸🇦", color: "#006C35", groupId: 4 },
  // Group F
  BRA: { name: "Brazil", flag: "🇧🇷", color: "#009C3B", groupId: 5 },
  SUI: { name: "Switzerland", flag: "🇨🇭", color: "#DA291C", groupId: 5 },
  KOR: { name: "South Korea", flag: "🇰🇷", color: "#003478", groupId: 5 },
  TUN: { name: "Tunisia", flag: "🇹🇳", color: "#E70013", groupId: 5 },
  // Group G
  FRA: { name: "France", flag: "🇫🇷", color: "#0055A4", groupId: 6 },
  NED: { name: "Netherlands", flag: "🇳🇱", color: "#FF6600", groupId: 6 },
  GHA: { name: "Ghana", flag: "🇬🇭", color: "#FCD116", groupId: 6 },
  CRC: { name: "Costa Rica", flag: "🇨🇷", color: "#002B7F", groupId: 6 },
  // Group H
  GER: { name: "Germany", flag: "🇩🇪", color: "#000000", groupId: 7 },
  URU: { name: "Uruguay", flag: "🇺🇾", color: "#0038A8", groupId: 7 },
  POL: { name: "Poland", flag: "🇵🇱", color: "#DC143C", groupId: 7 },
  NGA: { name: "Nigeria", flag: "🇳🇬", color: "#008753", groupId: 7 },
  // Group I
  ESP: { name: "Spain", flag: "🇪🇸", color: "#C60B1E", groupId: 8 },
  COL: { name: "Colombia", flag: "🇨🇴", color: "#FCD116", groupId: 8 },
  CMR: { name: "Cameroon", flag: "🇨🇲", color: "#007A5E", groupId: 8 },
  NZL: { name: "New Zealand", flag: "🇳🇿", color: "#012169", groupId: 8 },
  // Group J
  POR: { name: "Portugal", flag: "🇵🇹", color: "#006600", groupId: 9 },
  MXB: { name: "Mexico B", flag: "🇲🇽", color: "#A52A2A", groupId: 9 },
  ALG: { name: "Algeria", flag: "🇩🇿", color: "#006233", groupId: 9 },
  PAN: { name: "Panama", flag: "🇵🇦", color: "#005AAD", groupId: 9 },
  // Group K
  ITA: { name: "Italy", flag: "🇮🇹", color: "#008C45", groupId: 10 },
  SRB: { name: "Serbia", flag: "🇷🇸", color: "#C6363C", groupId: 10 },
  CIV: { name: "Ivory Coast", flag: "🇨🇮", color: "#F77F00", groupId: 10 },
  PAR: { name: "Paraguay", flag: "🇵🇾", color: "#0038A8", groupId: 10 },
  // Group L
  TUR: { name: "Turkiye", flag: "🇹🇷", color: "#E30A17", groupId: 11 },
  AUT: { name: "Austria", flag: "🇦🇹", color: "#ED2939", groupId: 11 },
  PER: { name: "Peru", flag: "🇵🇪", color: "#D91023", groupId: 11 },
  JOR: { name: "Jordan", flag: "🇯🇴", color: "#000000", groupId: 11 },
};

export const TEAM_CODES = Object.keys(TEAMS);

export function teamMeta(code) {
  return TEAMS[code] ?? { name: code, flag: "🏳️", color: "#666666", groupId: -1 };
}

/// Convert a 3-byte hex code (`0x425241` for "BRA") into the 3-letter team code.
export function hexToTeamCode(hex) {
  if (!hex || hex.length < 8) return null;
  const trimmed = hex.startsWith("0x") ? hex.slice(2) : hex;
  let s = "";
  for (let i = 0; i < 6; i += 2) {
    s += String.fromCharCode(parseInt(trimmed.slice(i, i + 2), 16));
  }
  return s.toUpperCase();
}

export function teamCodeToHex(code) {
  let hex = "0x";
  for (let i = 0; i < 3; i++) hex += code.charCodeAt(i).toString(16).padStart(2, "0");
  return hex;
}
