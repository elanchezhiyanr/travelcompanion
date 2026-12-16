/** @type {import("prettier").Config} */
export default {
    tabWidth: 4,
    printWidth: 120,
    trailingComma: "none",
    plugins: ["prettier-plugin-astro"],
    overrides: [{ files: "*.astro", options: { parser: "astro" } }]
};
