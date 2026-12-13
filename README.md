# ChatCompletions for Legacy iOS
## An AI chat client for older iPhone and iPad devices supporting OpenAI-compatible APIs and OpenWebUI.

ChatCompletions for Legacy iOS (forked from ChatGPT for Legacy iOS) is a universal client for older versions of iOS (supporting both iPhone and iPad) that lets you connect to OpenAI, any OpenAI-compatible endpoint, or your own self-hosted OpenWebUI server.

## Features
- **Multi-provider support:** Switch between OpenAI (with default or custom Base URL) and OpenWebUI directly in the in-app **Settings**.
- **Dynamic model selection:** Fetch and browse available models from your configured provider, or enter a model ID manually.
- **Thorough conversations with context:** Full multi-turn chat history automatically saved locally on your device.
- **Vision & image generation:** Attach photos for image analysis (automatically scaled for upload) or generate images via compatible endpoints.
- **Web Search (OpenWebUI):** Toggle web search right from the navigation bar or Settings when using OpenWebUI.
- **Universal iPhone & iPad UI:** Runs natively in portrait and landscape on iPad, with an adaptive chat layout, popover photo picker and share sheets, and a side-by-side conversation sidebar in landscape.

# Compatibility

| Compatibility  | iOS version | Devices | Remarks |
| ------------- | ------------- | ------------- | ------------- |
| Incompatible  | 5.x  | iPhone & iPad | Not supported at release |
| Compatible  | 6.x – 7.x | iPhone & iPad | Full universal support |
| Compatible  | 8.x – 10.x | iPhone & iPad | 32-bit compatible (`armv7`/`armv7s`); not optimized for iPhone 6 and 6+ |
| Incompatible  | 11+  | iPhone & iPad | 32-bit app only (`armv7`/`armv7s`); iOS 11+ dropped 32-bit support |

# How do I log in / configure a provider?
ChatCompletions for Legacy iOS connects using an API key and server URL:
- **OpenAI / OpenAI-compatible endpoints:** Enter an API key from [https://platform.openai.com/](https://platform.openai.com/) (or your compatible provider) and optionally customize the Base URL in **Settings**.
- **OpenWebUI:** Open **Settings**, select **OpenWebUI**, enter your server's Base URL and API key, tap **Save & Fetch Models**, and pick your model.

# Encountering issues, or need support?
If you're encountering issues, note what happened, how you triggered it, your iOS version, and your device type (e.g., iPhone or iPad), then open an issue on the [issues tab](https://github.com/alberalm/ChatCompletions-for-Legacy-iOS/issues).

# Credits

### Contributors
- [alberalm](https://github.com/alberalm) (ChatCompletions fork: OpenWebUI, custom endpoints, Web Search, iPad support)
- [bag.xml](https://github.com/bag-xml) (Original [ChatGPT for Legacy iOS](https://github.com/bag-xml/ChatGPT-for-Legacy-iOS))

### Libraries used
- [APLSlideMenu](https://github.com/apploft/APLSlideMenu)
- Base64
- NSURLConnection+FoundationCompletions.m (Also Updated OpenSSL Libraries and cURL headers)
- [TSMarkdownParser](https://github.com/laptobbe/TSMarkdownParser)
- [SVProgressHUD](https://github.com/SVProgressHUD/SVProgressHUD)
- [BButton](https://github.com/mattlawer/BButton)
