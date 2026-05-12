/** @type {import('next').NextConfig} */
const nextConfig = {
  transpilePackages: ["@worldcuppvp/shared"],
  webpack: (config, { dev, isServer }) => {
    if (dev) {
      if (isServer) {
        config.externals.push(
          "pino-pretty",
          "lokijs",
          "encoding",
          "@react-native-async-storage/async-storage",
        );
      }
      config.watchOptions = {
        ...config.watchOptions,
        followSymlinks: true,
        ignored: ["**/.git/**", "**/.next/**", "**/node_modules/!(@worldcuppvp)/**"],
      };
      config.resolve.symlinks = true;
    }
    return config;
  },
};

export default nextConfig;
