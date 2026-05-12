/** @type {import('tailwindcss').Config} */
module.exports = {
  darkMode: "class",
  content: [
    "./pages/**/*.{js,ts,jsx,tsx,mdx}",
    "./components/**/*.{js,ts,jsx,tsx,mdx}",
    "./app/**/*.{js,ts,jsx,tsx,mdx}",
    "./lib/**/*.{js,ts,jsx,tsx,mdx}",
  ],
  theme: {
    extend: {
      strokeWidth: {
        0.5: "0.5",
      },
      colors: {
        "nuke-red": "#991b1b",
        "alive-green": "#10b981",
        "vote-gold": "#f59e0b",
      },
    },
  },
};
