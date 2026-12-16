package app.nextak.nextak

import androidx.core.content.FileProvider

/**
 * App 內更新專用的 FileProvider（res/xml/update_paths.xml）。
 * 用自己的子類別，避免與外掛宣告的 FileProvider 在 manifest 合併時衝突。
 */
class UpdateFileProvider : FileProvider()
