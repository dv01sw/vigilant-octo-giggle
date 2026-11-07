import globals from "globals";
import js from "@eslint/js";
import jestPlugin from "eslint-plugin-jest";

export default [
  {
    ignores: ["**/babel.config.js", "**/vendor/**", "**/tailwind.config.js"],
  },
  js.configs.recommended,
  {
    languageOptions: {
      ecmaVersion: "latest",
      sourceType: "module",
      globals: {
        ...globals.browser,
      },
    },
    rules: {
      "no-unused-vars": [
        "error",
        {
          argsIgnorePattern: "^_",
          varsIgnorePattern: "^_",
        },
      ],
    },
  },
  {
    ...jestPlugin.configs["flat/recommended"],
    files: ["**/*.test.js", "**/*.spec.js"],
    languageOptions: {
      ...jestPlugin.configs["flat/recommended"].languageOptions,
      globals: { ...jestPlugin.configs["flat/recommended"].languageOptions.globals, ...globals.node },
    },
  },
];
