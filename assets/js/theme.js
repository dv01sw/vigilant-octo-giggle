export const getThemeIsDark = () => {
  const theme = document.documentElement.getAttribute("data-theme");
  return (
    theme === "dark" ||
    (!theme && window.matchMedia("(prefers-color-scheme: dark)").matches)
  );
};
