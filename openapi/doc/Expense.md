# openapi.model.Expense

## Load the model package
```dart
import 'package:openapi/api.dart';
```

## Properties
Name | Type | Description | Notes
------------ | ------------- | ------------- | -------------
**title** | **String** |  | 
**category** | **String** | The expense category as free text. No longer enum-constrained: categories are managed as data (see the /categories endpoints) so the AI (or user) can introduce new ones. On create/update the server find-or-creates the matching category (case-insensitive).  | 
**amount** | **double** |  | 
**description** | **String** |  | [optional] 
**subcategory** | **String** | Optional free-text secondary tag for expenses that span two categories (e.g. \"Hundehaftpflichtversicherung\" is insurance but also pet-related). Not enum-constrained on purpose — revisit if this needs structure later.  | [optional] 
**verdict** | **int** | Pfennig Fuchser's rating of the spending decision, set by /classify in the same AI call as the comment: -2 wasteful, -1 questionable, 0 neutral, +1 reasonable, +2 sensible. Absent for manually entered expenses. The server rejects values outside -2..2 and non-integers with 400. PUT /expenses/{id} is a full replacement, also for this field: a missing or null verdict clears the stored one. To keep the verdict when editing, the client sends the stored value back unchanged (unless the expense was classified again).  | [optional] 
**id** | **int** |  | 
**timestamp** | [**DateTime**](DateTime.md) |  | 

[[Back to Model list]](../README.md#documentation-for-models) [[Back to API list]](../README.md#documentation-for-api-endpoints) [[Back to README]](../README.md)


